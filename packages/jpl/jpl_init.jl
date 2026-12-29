# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL7 (packages/jpl/src/main/c/jpl.c, lines 2857-3210): the initialisation of JPL and of the Prolog engine as the
# Java side needs it.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM is reached by `ccall` through the function table of its `JNIEnv`.
# (2) the C statics are one `jpl_statics` record per kernel, the first argument of the functions that need them; `ld`
#     is the engine, and `PL_initialise` and `PL_is_initialised` are those of its global data.
# (3) `argv` is a `Vector{String}`: no `malloc`, so the message for its failure is never thrown.
# (4) the run of `(*env)->FindClass`, `NewGlobalRef`, `DeleteLocalRef` in one `||` chain is a loop over the same
#     names in the same order, which stops at the same failure.
# (5) the `DEBUG()` messages are not written.
# (6) NOT RUN: no test of this library has been run.

# PORT: jpl.c jpl_num_initial_default_args
"The number of JPL's default arguments of `PL_initialise`."
function jpl_num_initial_default_args()::Int
    return length(default_args)
end

# ORIGINAL (S13JPL7): one link of jpl_do_jpl_init's `||` chain: `FindClass`, `NewGlobalRef`, `DeleteLocalRef`.
"A global reference to the Java class `name`; `C_NULL` if it is not found or cannot be referred to."
function _jpl_find_class_global(env::Ptr{Cvoid}, name::String)::jobject
    tc = @jni_waits ccall(
        jni_function(env, jni_env_slot.FindClass), jobject, (Ptr{Cvoid}, Cstring), env, name
    )
    tc == C_NULL && return C_NULL
    ref = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        tc
    )
    ref == C_NULL && return C_NULL
    ccall(
        jni_function(env, jni_env_slot.DeleteLocalRef),
        Cvoid,
        (Ptr{Cvoid}, jobject),
        env,
        tc
    )
    return ref
end

# ORIGINAL (S13JPL7): jpl.c's `(*env)->ThrowNew(env, jJPLException_c, msg)`, which it writes at each error label.
"Throw a `JPLException` with `msg` in the thread of `env`; a NUL in `msg` is sent as a space."
function _jpl_throw_new(jpl::jpl_statics, env::Ptr{Cvoid}, msg::String)::Nothing
    text = replace(msg, '\0' => ' ')
    ccall(
        jni_function(env, jni_env_slot.ThrowNew), jint, (Ptr{Cvoid}, jobject, Cstring),
        env, jpl.jJPLException_c, text
    )
    return nothing
end

# PORT: jpl.c jpl_do_jpl_init
# DIVERGES: (1), (2), (4), (5)
"Find the classes and fields JPL needs and make the default init args; `false` with an exception if that fails."
function jpl_do_jpl_init(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    jpl.jpl_status != JPL_INIT_RAW && return true   # jpl init already attempted?
    msg = _jpl_do_jpl_init_body(jpl, env)
    if msg === nothing
        jpl.jpl_status = JPL_INIT_PVM_MAYBE
        return true
    end
    jpl.jpl_status = JPL_INIT_JPL_FAILED            # err:
    _jpl_throw_new(jpl, env, msg)
    return false
end

# ORIGINAL (S13JPL7): the body of jpl_do_jpl_init up to its `goto err`s; the value is the `msg` of the one taken.
"`nothing` if every class, field and default argument is made, else the message to throw."
function _jpl_do_jpl_init_body(jpl::jpl_statics, env::Ptr{Cvoid})::Union{Nothing, String}
    # prerequisites for setting initial default args into String[] pvm_dia
    msg = "jpl_do_jpl_init(): failed to find java.lang.String or create String[] pvm_dia"
    jpl.jString_c = _jpl_find_class_global(env, "java/lang/String")
    jpl.jString_c == C_NULL && return msg
    ta = ccall(
        jni_function(env, jni_env_slot.NewObjectArray), jobject,
        (Ptr{Cvoid}, jsize, jobject, jobject),
        env, jpl_num_initial_default_args(), jpl.jString_c, C_NULL
    )
    ta == C_NULL && return msg
    jpl.pvm_dia = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        ta
    )
    jpl.pvm_dia == C_NULL && return msg
    ccall(
        jni_function(env, jni_env_slot.DeleteLocalRef),
        Cvoid,
        (Ptr{Cvoid}, jobject),
        env,
        ta
    )

    # copy the initial default args into String[] pvm_dia
    for (i, arg) in enumerate(default_args)
        to = ccall(
            jni_function(env, jni_env_slot.NewStringUTF),
            jobject,
            (Ptr{Cvoid}, Cstring),
            env,
            arg
        )
        to == C_NULL &&
            return "jpl_do_jpl_init(): failed to convert an initial default arg to a String"
        ccall(
            jni_function(env, jni_env_slot.SetObjectArrayElement), Cvoid,
            (Ptr{Cvoid}, jobject, jsize, jobject),
            env, jpl.pvm_dia, i - 1, to
        )                                           # any errors/exceptions to be handled here?
    end

    msg = "jpl_do_jpl_init(): failed to find org.jpl7.* or org.jpl7.fli.* classes"
    for (name, field) in (
        ("org/jpl7/JPLException", :jJPLException_c), ("org/jpl7/fli/term_t", :jTermT_c),
        ("org/jpl7/fli/atom_t", :jAtomT_c), ("org/jpl7/fli/functor_t", :jFunctorT_c),
        ("org/jpl7/fli/fid_t", :jFidT_c), ("org/jpl7/fli/predicate_t", :jPredicateT_c),
        ("org/jpl7/fli/qid_t", :jQidT_c), ("org/jpl7/fli/module_t", :jModuleT_c),
        ("org/jpl7/fli/engine_t", :jEngineT_c), ("org/jpl7/fli/LongHolder", :jLongHolder_c),
        ("org/jpl7/fli/PointerHolder", :jPointerHolder_c),
        ("org/jpl7/fli/IntHolder", :jIntHolder_c),
        ("org/jpl7/fli/Int64Holder", :jInt64Holder_c),
        ("org/jpl7/fli/DoubleHolder", :jDoubleHolder_c),
        ("org/jpl7/fli/StringHolder", :jStringHolder_c),
        ("org/jpl7/fli/ObjectHolder", :jObjectHolder_c),
        ("org/jpl7/fli/BooleanHolder", :jBooleanHolder_c)
    )
        ref = _jpl_find_class_global(env, name)
        setfield!(jpl, field, ref)
        ref == C_NULL && return msg
    end
    for (field, class, sig) in (
        (:jLongHolderValue_f, :jLongHolder_c, "J"),
        (:jPointerHolderValue_f, :jPointerHolder_c, "J"),
        (:jIntHolderValue_f, :jIntHolder_c, "I"),
        (:jInt64HolderValue_f, :jInt64Holder_c, "J"),
        (:jDoubleHolderValue_f, :jDoubleHolder_c, "D"),
        (:jStringHolderValue_f, :jStringHolder_c, "Ljava/lang/String;"),
        (:jObjectHolderValue_f, :jObjectHolder_c, "Ljava/lang/Object;"),
        (:jBooleanHolderValue_f, :jBooleanHolder_c, "Z")
    )
        id = @jni_waits ccall(
            jni_function(env, jni_env_slot.GetFieldID), jobject,
            (Ptr{Cvoid}, jobject, Cstring, Cstring),
            env, getfield(jpl, class)::jobject, "value", sig
        )
        setfield!(jpl, field, id)
        id == C_NULL && return msg
    end
    return nothing
end

# PORT: jpl.c jpl_post_pvm_init
# DIVERGES: (1), (2), (5)
"Set up JPL's state once the engine is initialised with `argv`; `false` with an exception if that fails."
function jpl_post_pvm_init(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, argc::Int, argv::Vector{String}
)::Bool where {T}
    msg = _jpl_post_pvm_init_body(jpl, ld, env, argc, argv)
    if msg === nothing
        jpl.jpl_status = JPL_INIT_OK
        return true
    end
    _jpl_throw_new(jpl, env, msg)                   # err:
    jpl.jpl_status = JPL_INIT_PVM_FAILED
    return false
end

# ORIGINAL (S13JPL7): the body of jpl_post_pvm_init up to its `goto err`s; the value is the `msg` of the one taken.
"`nothing` if the actual init args are copied and the engine pool made, else the message to throw."
function _jpl_post_pvm_init_body(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, argc::Int, argv::Vector{String}
)::Union{Nothing, String} where {T}
    # Prolog VM is already initialised (by us or by other party): retire default init args and set up actual ones
    jpl.pvm_dia = C_NULL                            # probably oughta delete (global) ref to former args...
    msg = "jpl_post_pvm_init(): failed to copy actual init args"
    ta = ccall(
        jni_function(env, jni_env_slot.NewObjectArray), jobject,
        (Ptr{Cvoid}, jsize, jobject, jobject),
        env, argc, jpl.jString_c, C_NULL
    )
    ta == C_NULL && return msg
    jpl.pvm_aia = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        ta
    )
    jpl.pvm_aia == C_NULL && return msg
    ccall(
        jni_function(env, jni_env_slot.DeleteLocalRef),
        Cvoid,
        (Ptr{Cvoid}, jobject),
        env,
        ta
    )
    for i in 1:argc
        to = ccall(
            jni_function(env, jni_env_slot.NewStringUTF),
            jobject,
            (Ptr{Cvoid}, Cstring),
            env,
            argv[i]
        )
        to == C_NULL &&
            return "jpl_post_pvm_init(): failed to convert actual PL init arg to String"
        ccall(
            jni_function(env, jni_env_slot.SetObjectArrayElement), Cvoid,
            (Ptr{Cvoid}, jobject, jsize, jobject),
            env, jpl.pvm_aia, i - 1, to
        )
    end
    create_pool_engines(jpl) != 0 &&
        return "jpl_post_pvm_init(): failed to create Prolog engine pool"
    return nothing
end

# PORT: jpl.c jpl_test_pvm_init
# DIVERGES: (1), (2), (5)
"`true` if the engine is initialised and JPL set up for it, `false` if not yet; `false` with an exception on error."
function jpl_test_pvm_init(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    if jpl.jpl_status == JPL_INIT_RAW
        msg = "jpl_test_pvm_init(): called while jpl_status == JPL_INIT_RAW"
    elseif jpl.jpl_status == JPL_INIT_JPL_FAILED || jpl.jpl_status == JPL_INIT_PVM_FAILED
        msg = "jpl_test_pvm_init(): initialisation has already failed"
    elseif jpl.jpl_status == JPL_INIT_OK
        return true
    elseif jpl.jpl_status == JPL_INIT_PVM_MAYBE
        # tested each time (if not already initialised) in case other foreign code inits the PVM
        initialised, argc, argv = PL_is_initialised(ld.GD)
        initialised || return false                 # not an exceptional condition
        return jpl_post_pvm_init(jpl, ld, env, argc, argv)
    else
        msg = "jpl_test_pvm_init(): unknown jpl_status value"
    end
    _jpl_throw_new(jpl, env, msg)                   # err:
    jpl.jpl_status = JPL_INIT_PVM_FAILED
    return false
end

# PORT: jpl.c jpl_do_pvm_init
# DIVERGES: (1), (2), (3), (5)
"Initialise the engine from the default init args and set JPL up for it; `false` with an exception on error."
function jpl_do_pvm_init(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    argv = String[]
    msg = _jpl_do_pvm_init_body(jpl, ld, env, argv)
    if msg === nothing
        setPrologFlag(ld.GD, "gc_thread", FT_BOOL, false, 0)    # PL_set_prolog_flag("gc_thread", PL_BOOL, FALSE)
        return jpl_post_pvm_init(jpl, ld, env, length(argv), argv)
    end
    jpl.jpl_status = JPL_INIT_PVM_FAILED            # err:
    _jpl_throw_new(jpl, env, msg)
    return false
end

# ORIGINAL (S13JPL7): the body of jpl_do_pvm_init up to its `goto err`s; the value is the `msg` of the one taken.
"Copy the default init args to `argv` and initialise the engine with them; `nothing`, or the message to throw."
function _jpl_do_pvm_init_body(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, argv::Vector{String}
)::Union{Nothing, String} where {T}
    # redundant prerequisites check
    jpl.jpl_status != JPL_INIT_PVM_MAYBE &&
        return "jpl_do_pvm_init(): called while jpl_status != JPL_INIT_PVM_MAYBE"
    jpl.pvm_dia == C_NULL && return "jpl_do_pvm_init(): pvm_dia == NULL"
    argc = ccall(
        jni_function(env, jni_env_slot.GetArrayLength),
        jsize,
        (Ptr{Cvoid}, jobject),
        env,
        jpl.pvm_dia
    )
    argc <= 0 && return "jpl_do_pvm_init(): there are fewer than 1 default init args"
    for i in 0:(argc - 1)
        arg = ccall(
            jni_function(env, jni_env_slot.GetObjectArrayElement), jobject,
            (Ptr{Cvoid}, jobject, jsize),
            env, jpl.pvm_dia, i
        )
        cp = ccall(
            jni_function(env, jni_env_slot.GetStringUTFChars), Ptr{UInt8},
            (Ptr{Cvoid}, jobject, Ptr{jboolean}),
            env, arg, C_NULL
        )
        push!(argv, unsafe_string(cp))
        ccall(
            jni_function(env, jni_env_slot.ReleaseStringUTFChars), Cvoid,
            (Ptr{Cvoid}, jobject, Ptr{UInt8}),
            env, arg, cp
        )
    end
    PL_initialise!(ld.GD, ld, argv) || return "jpl_do_pvm_init(): PL_initialise() failed"   # NB not (const char**)
    return nothing
end

# PORT: jpl.c jpl_ensure_jpl_init_1
"`jpl_do_jpl_init` under the JVM initialisation mutex."
function jpl_ensure_jpl_init_1(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    lock(jpl.jvm_init_mutex)
    r = jpl_do_jpl_init(jpl, env)
    unlock(jpl.jvm_init_mutex)
    return r
end

# PORT: jpl.c jpl_ensure_pvm_init_1
"Ensure JPL, then the engine, is initialised, under the PVM initialisation mutex."
function jpl_ensure_pvm_init_1(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    lock(jpl.pvm_init_mutex)
    jpl_ensure_jpl_init(jpl, env) || return false
    r = jpl_test_pvm_init(jpl, ld, env) || jpl_do_pvm_init(jpl, ld, env)
    unlock(jpl.pvm_init_mutex)
    return r
end

# PORT: jpl.c jpl_ensure_jpl_init
"`true` once JPL is out of its raw state, initialising it if need be."
function jpl_ensure_jpl_init(jpl::jpl_statics, env::Ptr{Cvoid})::Bool
    return jpl.jpl_status != JPL_INIT_RAW || jpl_ensure_jpl_init_1(jpl, env)
end

# PORT: jpl.c jpl_ensure_pvm_init
"`true` once JPL and the engine are fully initialised, initialising them if need be."
function jpl_ensure_pvm_init(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    return jpl.jpl_status == JPL_INIT_OK || jpl_ensure_pvm_init_1(jpl, ld, env)
end
