# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL10 (packages/jpl/src/main/c/jpl.c, lines 3585-4590): the Java-wrapped foreign interface, the natives of
# `org.jpl7.fli.Prolog`. Each keeps the name of its C function; `jpl_fli_natives` (end of the file) holds what
# RegisterNatives takes. Expected behaviour is read from the C; the signatures are those of
# src/main/java/org/jpl7/fli/Prolog.java.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM calls these as `@cfunction` entries registered with RegisterNatives, not by symbol
#     name; the JNI functions are reached by `ccall` through the `JNIEnv` table.
# (2) a `@cfunction` entry has no `LD` and no C statics: both are found from `jpl_native_state.ldmain`, the engine as
#     `_swipl_with_engine` (packages/swipy) finds it. No database, no engine on the calling thread, or a Julia
#     exception (which must not cross into the JVM; it is written to stderr) gives the native its failure value.
# (3) a `term_t`, `qid_t` or `fid_t` crosses as its integer, an `atom_t` or `functor_t` as its word. A module, a
#     predicate and an engine are objects here: they cross as the index of a table (`_jpl_handle`).
# (4) a converter that writes through a pointer returns the value, or `nothing` where it fails.
# (5) the `DEBUG()` messages are not written, nor what is computed only for them.
# (6) NOT RUN: no test of these natives has been run.

#                    ******************************
#                    *      THE ENTRY'S STATE     *
#                    ******************************

# ORIGINAL (S13JPL12): a holder getter's `(found, value)` as the entries read it.
"The value a holder getter found, `nothing` when the holder is null."
_jpl_value((found, value)::Tuple{Bool, jpl_pointer})::Union{Nothing, jpl_pointer} =
    found ? value : nothing

# ORIGINAL (S13JPL10): difference 3.
"The number Java holds for `obj`: one per object, never 0."
function _jpl_handle(obj::Union{AbstractLocalData, module_t, procedure})::Int
    return lock(jpl_native_state.lock) do
        i = findfirst(x -> x === obj, jpl_native_state.handles)
        i === nothing || return i
        push!(jpl_native_state.handles, obj)
        return length(jpl_native_state.handles)
    end
end

# ORIGINAL (S13JPL10): difference 3.
"The object of the number `h`, or `nothing`."
function _jpl_object(h::Int)::Union{Nothing, AbstractLocalData, module_t, procedure}
    return lock(jpl_native_state.lock) do
        return if 1 <= h <= length(jpl_native_state.handles)
            jpl_native_state.handles[h]
        else
            nothing
        end
    end
end

# ORIGINAL (S13JPL10): difference 2.
"`f(jpl, gd, ldmain)` for an entry that needs no engine; `onerror` without a database or when it throws."
function _jpl_native(f::F, onerror::R)::R where {F, R}
    ldmain = jpl_native_state.ldmain
    ldmain === nothing && return onerror
    try
        # A dynamic call: `ldmain` has no term type here, and a direct call would make inference go through the kernel without it.
        return Base.invokelatest(_jpl_call, f, ldmain)::R
    catch err
        Base.invokelatest(showerror, Core.stderr, err)
        println(Core.stderr)
        return onerror
    end
end

# ORIGINAL (S13JPL10): difference 2; the barrier that gives the database its term type.
function _jpl_call(f::F, ldmain::PL_local_data{T}) where {F, T}
    gd = _query_gd(ldmain)
    return f(gd.jpl, gd, ldmain)
end

# ORIGINAL (S13JPL10): difference 2.
"`f(jpl, gd, ld)` with the engine of the calling task; `onerror` when it has none."
function _jpl_engine_native(f::F, onerror::R)::R where {F, R}
    return _jpl_native(onerror) do jpl, gd, _
        ld = GET_LD(gd)
        ld === nothing && return onerror
        return f(jpl, gd, ld)
    end
end

#                    ******************************
#                    *          JNI CALLS         *
#                    ******************************

# ORIGINAL (S13JPL10): C's `(*env)->AllocObject`.
function _jpl_AllocObject(env::Ptr{Cvoid}, class::jobject)::jobject
    f = jni_function(env, jni_env_slot.AllocObject)
    return ccall(f, jobject, (Ptr{Cvoid}, jobject), env, class)
end

# ORIGINAL (S13JPL10): C's `(*env)->NewStringUTF`.
function _jpl_NewStringUTF(env::Ptr{Cvoid}, s::String)::jobject
    f = jni_function(env, jni_env_slot.NewStringUTF)
    return ccall(f, jobject, (Ptr{Cvoid}, Cstring), env, s)
end

# ORIGINAL (S13JPL10): C's `(*env)->GetStringUTFChars`.
# DIVERGES (the helper below, which has no upstream twin): the characters are copied
# and released at once; `nothing` for a null string.
function _jpl_GetStringUTFChars(env::Ptr{Cvoid}, s::jobject)::Union{Nothing, String}
    s == C_NULL && return nothing
    f = jni_function(env, jni_env_slot.GetStringUTFChars)
    p = ccall(f, Ptr{UInt8}, (Ptr{Cvoid}, jobject, Ptr{Cvoid}), env, s, C_NULL)
    p == C_NULL && return nothing
    text = unsafe_string(p)
    g = jni_function(env, jni_env_slot.ReleaseStringUTFChars)
    ccall(g, Cvoid, (Ptr{Cvoid}, jobject, Ptr{UInt8}), env, s, p)
    return text
end

# ORIGINAL (S13JPL10): the word of an `atom_t` or `functor_t` holder's value (difference 3).
_jpl_word(v::Int)::word = reinterpret(word, v)

#                    ******************************
#                    *  JAVA-WRAPPED FLI, PART 1  *
#                    ******************************

# PORT: jpl.c Java_org_jpl7_fli_Prolog_action_1abort
# DIVERGES: (1), (2)
function Java_org_jpl7_fli_Prolog_action_1abort(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_engine_native(jint(-2)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jint(-2)
        return jint(PL_action(gd, ld, PL_ACTION_ABORT))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_atom_1chars
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_atom_1chars(
    env::Ptr{Cvoid}, jProlog::jobject, jatom::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        a = _jpl_value(getAtomValue(jpl, env, jatom))
        a === nothing && return C_NULL
        lref = jni_atom_to_String(jpl, ld, env, _atom_value(ld, _jpl_word(a)))
        return lref === nothing ? C_NULL : lref
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_attach_1engine
# DIVERGES: (1), (2), (3), (5). The calling thread need not have an engine.
function Java_org_jpl7_fli_Prolog_attach_1engine(
    env::Ptr{Cvoid}, jProlog::jobject, jengine::jobject
)::jint
    return _jpl_native(jint(-2)) do jpl, gd, ldmain
        jpl_ensure_pvm_init(jpl, env) || return jint(-2)    # libpl could not be initialised
        h = _jpl_value(getPointerValue(jpl, env, jengine))
        h === nothing && return jint(-3)                    # null engine holder
        engine = _jpl_object(h)
        engine isa AbstractLocalData || return jint(-1)
        rc, _ = PL_set_engine(engine)
        return rc == PL_ENGINE_SET ? jint(0) : jint(-1)     # bad engine status
    end
end

# ORIGINAL (S13JPLX): `pthread_key_create` under `jpl_key_done`: done once; `jpl_key_exiting` is set at process exit,
# where upstream runs no thread-key destructor.
const jpl_key_done = Threads.Atomic{Bool}(false)
const jpl_key_exiting = Threads.Atomic{Bool}(false)

# PORT: jpl.c java_thread_done
# DIVERGES: `Sdprintf` is `Core.println` to `io`, which a finalizer may call.
function java_thread_done(
    @nospecialize(e::Union{Nothing, AbstractLocalData}), io::I=Core.stderr
)::Nothing where {I <: IO}
    if e !== nothing
        text = "Warning: Java thread used Prolog.create_engine() but\nWarning: did not call Prolog.destroy_engine()\n"
        # `Core.print` has methods for Julia's own two streams only, and only it may run in a finalizer
        io isa Core.CoreSTDERR ? Core.print(io, text) : print(io, text)
    end
    return nothing
end

# ORIGINAL (S13JPLX): the value of the thread key `jpl_key` in the task's local storage. A Julia task has no end hook,
# so upstream's destructor is this object's finalizer: it runs when the collector finds the task gone, not when the
# thread ends, and not at all if that collection never comes. `e` is `nothing` after `destroy_engine()`.
mutable struct jpl_key_value
    e::Union{Nothing, AbstractLocalData}

    function jpl_key_value(e::Union{Nothing, AbstractLocalData})
        return finalizer(jpl_key_destructor, new(e))
    end
end

# ORIGINAL (S13JPLX): the finalizer of `jpl_key_value`: `java_thread_done` of the value, none at process exit.
function jpl_key_destructor(value::jpl_key_value, io::IO=Core.stderr)::Nothing
    jpl_key_exiting[] || java_thread_done(value.e, io)
    return nothing
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_create_1engine
# DIVERGES: (1), (2). Upstream's thread key `jpl_key` is a `jpl_key_value` in the task's local storage.
function Java_org_jpl7_fli_Prolog_create_1engine(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_native(jint(-2)) do jpl, gd, ldmain
        jpl_ensure_pvm_init(jpl, env) || return jint(-2)
        if PL_thread_self() == -1
            if Threads.atomic_cas!(jpl_key_done, false, true) == false
                atexit(() -> (jpl_key_exiting[]=true; nothing))
            end
            if PL_thread_attach_engine(ldmain) != 0                  # C truth value
                _, e = PL_set_engine(PL_ENGINE_CURRENT)
                task_local_storage(:jpl_key, jpl_key_value(e))
                return jint(0)
            end
            return jint(-1)                                          # could not create engine
        end
        id, _ = current_pool_engine_handle(jpl)
        id > 0 && return jint(-2)                                    # already attached to a pool engine
        println(Core.stderr, "Already has engine ", PL_thread_self())
        return jint(0)
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_destroy_1engine
# DIVERGES: (1), (2); the task's local storage for `jpl_key`.
function Java_org_jpl7_fli_Prolog_destroy_1engine(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_native(jint(-2)) do jpl, gd, ldmain
        jpl_ensure_pvm_init(jpl, env) || return jint(-2)
        value = get(task_local_storage(), :jpl_key, nothing)
        (value isa jpl_key_value && value.e !== nothing) || return jint(-1)
        value.e = nothing                                            # pthread_setspecific(jpl_key, NULL)
        delete!(task_local_storage(), :jpl_key)
        PL_thread_destroy_engine()
        return jint(0)
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_close_1query
# DIVERGES: (1), (2), (4), (5)
function Java_org_jpl7_fli_Prolog_close_1query(
    env::Ptr{Cvoid}, jProlog::jobject, jqid::jobject
)::Cvoid
    return _jpl_engine_native(nothing) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return nothing
        qid = _jpl_value(getQIDValue(jpl, env, jqid))
        qid === nothing || PL_close_query(ld, qid)
        return nothing
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_compare
# DIVERGES: (1), (2), (4), (5)
function Java_org_jpl7_fli_Prolog_compare(
    env::Ptr{Cvoid}, jProlog::jobject, jterm1::jobject, jterm2::jobject
)::jint
    return _jpl_engine_native(jint(-2)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jint(-2)
        term1 = _jpl_value(getTermValue(jpl, env, jterm1))
        term1 === nothing && return jint(-2)
        term2 = _jpl_value(getTermValue(jpl, env, jterm2))
        term2 === nothing && return jint(-2)
        return jint(PL_compare(ld, term1, term2))           # -1, 0 or 1
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_cons_1functor_1v
# DIVERGES: (1), (2), (4). TRUE when a holder is null, as upstream.
function Java_org_jpl7_fli_Prolog_cons_1functor_1v(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jfunctor::jobject, jterm0::jobject
)::jboolean
    return _jpl_engine_native(jboolean(1)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(1)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(1)
        functor = _jpl_value(getFunctorValue(jpl, env, jfunctor))
        functor === nothing && return jboolean(1)
        term0 = _jpl_value(getTermValue(jpl, env, jterm0))
        term0 === nothing && return jboolean(1)
        return jboolean(PL_cons_functor_v(ld, term, _jpl_word(functor), term0))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_copy_1term_1ref
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_copy_1term_1ref(
    env::Ptr{Cvoid}, jProlog::jobject, jfrom::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        term = _jpl_value(getTermValue(jpl, env, jfrom))
        term === nothing && return C_NULL
        rval = _jpl_AllocObject(env, jpl.jTermT_c)
        rval == C_NULL && return C_NULL
        term2 = PL_copy_term_ref(ld, term)
        term2 != 0 && setUIntPtrValue(jpl, env, rval, term2) && return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_current_1query
# DIVERGES: (1), (2)
function Java_org_jpl7_fli_Prolog_current_1query(env::Ptr{Cvoid}, jProlog::jobject)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        qid = PL_current_query(ld)
        qid == 0 && return C_NULL
        rval = _jpl_AllocObject(env, jpl.jQidT_c)
        rval != C_NULL && setUIntPtrValue(jpl, env, rval, qid) && return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_current_1engine
# DIVERGES: (1), (2), (3)
function Java_org_jpl7_fli_Prolog_current_1engine(
    env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        PL_thread_self() == -1 && return C_NULL
        _, engine = current_pool_engine_handle(jpl)
        engine === nothing && return C_NULL
        rval = _jpl_AllocObject(env, jpl.jEngineT_c)
        rval != C_NULL && setPointerValue(jpl, env, rval, _jpl_handle(engine)) &&
            return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_current_1engine_1is_1pool
# DIVERGES: (1), (2)
function Java_org_jpl7_fli_Prolog_current_1engine_1is_1pool(
    env::Ptr{Cvoid}, jProlog::jobject
)::jboolean
    return _jpl_native(jboolean(0)) do jpl, gd, ldmain
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        return jboolean(current_pool_engine(jpl) >= 0)
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_exception
# DIVERGES: (1), (2), (4), (5). A `term_t` object is made whether or not there is an exception, as upstream.
function Java_org_jpl7_fli_Prolog_exception(
    env::Ptr{Cvoid}, jProlog::jobject, jqid::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        qid = _jpl_value(getQIDValue(jpl, env, jqid))
        qid === nothing && return C_NULL
        term = PL_exception(ld, qid)
        term_t_ = _jpl_AllocObject(env, jpl.jTermT_c)
        term_t_ != C_NULL && setUIntPtrValue(jpl, env, term_t_, term) && return term_t_
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1arg
# DIVERGES: (1), (2), (4). `jindex` is the `int` that Prolog.java declares.
function Java_org_jpl7_fli_Prolog_get_1arg(
    env::Ptr{Cvoid}, jProlog::jobject, jindex::jint, jterm::jobject, jarg::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jarg != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        arg = PL_new_term_ref(ld)
        return jboolean(
            arg != 0 && PL_get_arg(ld, Int(jindex), term, arg) &&
                setUIntPtrValue(jpl, env, jarg, arg)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1atom_1chars
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_get_1atom_1chars(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jstring_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jstring_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        a = PL_get_atom(ld, term)
        a === nothing && return jboolean(0)
        string_ = jni_atom_to_String(jpl, ld, env, a)
        return jboolean(
            string_ !== nothing && setStringValue(jpl, env, jstring_holder, string_)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1jref_1object
# DIVERGES: (1), (2), (4). The blob test and `ref->iref` are `jni_tag_to_iref`, which does the same.
function Java_org_jpl7_fli_Prolog_get_1jref_1object(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jobject_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jobject_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        a = PL_get_atom(ld, term)
        a === nothing && return jboolean(0)
        iref = jni_tag_to_iref(jpl, ld, a)
        iref === nothing && return jboolean(0)
        return jboolean(setObjectValue(jpl, env, jobject_holder, jobject(UInt(iref))))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1c_1lib_1version
# DIVERGES: (1)
function Java_org_jpl7_fli_Prolog_get_1c_1lib_1version(
    env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    return _jpl_NewStringUTF(env, jpl_c_lib_version())
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1float
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_get_1float(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jdouble_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jdouble_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        d = PL_get_float(ld, term)
        return jboolean(d !== nothing && setDoubleValue(jpl, env, jdouble_holder, d))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1integer
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_get_1integer(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jint64_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jint64_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        i64 = PL_get_int64(ld, term)
        return jboolean(i64 !== nothing && setLongValue(jpl, env, jint64_holder, i64))
    end
end

#                    ******************************
#                    *  JAVA-WRAPPED FLI, PART 2  *
#                    ******************************

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1integer_1big
# DIVERGES: (1), (2), (4). `jbigint_holder` is trusted to be a StringHolder, as upstream.
function Java_org_jpl7_fli_Prolog_get_1integer_1big(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jbigint_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jbigint_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        bigint = PL_get_chars(ld, term, CVT_INTEGER)
        bigint === nothing && return jboolean(0)
        jbigint = _jpl_NewStringUTF(env, String(bigint))
        return jboolean(
            jbigint != C_NULL && setStringValue(jpl, env, jbigint_holder, jbigint)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1rational
# DIVERGES: (1), (2), (4). `jrational_holder` is trusted to be a StringHolder, as upstream.
function Java_org_jpl7_fli_Prolog_get_1rational(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jrational_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jrational_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        rational = PL_get_chars(ld, term, CVT_RATIONAL)
        rational === nothing && return jboolean(0)
        jrational = _jpl_NewStringUTF(env, String(rational))
        return jboolean(
            jrational != C_NULL && setStringValue(jpl, env, jrational_holder, jrational)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1name_1arity
# DIVERGES: (1), (2), (4). The arity is cut to a `jint`, as upstream's cast.
function Java_org_jpl7_fli_Prolog_get_1name_1arity(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jname_holder::jobject,
    jarity_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (
            jpl_ensure_pvm_init(jpl, env) && jname_holder != C_NULL &&
            jarity_holder != C_NULL
        ) ||
            return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        na = PL_get_name_arity(ld, term)
        na === nothing && return jboolean(0)
        atom, arity = na
        jname = jni_atom_to_String(jpl, ld, env, atom)
        jname === nothing && return jboolean(0)
        return jboolean(
            setStringValue(jpl, env, jname_holder, jname) &&
                setIntValue(jpl, env, jarity_holder, arity % jint)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1string_1chars
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_get_1string_1chars(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jstring_holder::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jstring_holder != C_NULL) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        string_ = jni_string_to_String(jpl, ld, env, term)
        return jboolean(
            string_ !== nothing && setStringValue(jpl, env, jstring_holder, string_)
        )
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_new_1atom
# DIVERGES: (1), (2), (3), (4)
function Java_org_jpl7_fli_Prolog_new_1atom(
    env::Ptr{Cvoid}, jProlog::jobject, jname::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        atom = jni_String_to_atom(jpl, ld, env, jname)
        atom === nothing && return C_NULL
        PL_register_atom(ld, atom)      # C's PL_new_atom_wchars: held by the atom_t until Prolog.unregister_atom
        rval = _jpl_AllocObject(env, jpl.jAtomT_c)
        rval != C_NULL &&
            setUIntPtrValue(jpl, env, rval, reinterpret(Int, _atom_word!(ld, atom))) &&
            return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_new_1functor
# DIVERGES: (1), (2), (3), (4). `jarity` is the `int` that Prolog.java declares.
function Java_org_jpl7_fli_Prolog_new_1functor(
    env::Ptr{Cvoid}, jProlog::jobject, jatom::jobject, jarity::jint
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jarity >= 0) || return C_NULL
        a = _jpl_value(getAtomValue(jpl, env, jatom))
        a === nothing && return C_NULL
        rval = _jpl_AllocObject(env, jpl.jFunctorT_c)
        rval == C_NULL && return C_NULL
        functor = PL_new_functor(ld, _atom_value(ld, _jpl_word(a)), Int(jarity))
        functor != 0 && setUIntPtrValue(jpl, env, rval, reinterpret(Int, functor)) &&
            return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_new_1module
# DIVERGES: (1), (2), (3), (4)
function Java_org_jpl7_fli_Prolog_new_1module(
    env::Ptr{Cvoid}, jProlog::jobject, jatom::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        a = _jpl_value(getAtomValue(jpl, env, jatom))
        a === nothing && return C_NULL
        m = PL_new_module(ld, _atom_value(ld, _jpl_word(a)))
        rval = _jpl_AllocObject(env, jpl.jModuleT_c)
        rval != C_NULL && setPointerValue(jpl, env, rval, _jpl_handle(m)) && return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_new_1term_1ref
# DIVERGES: (1), (2)
function Java_org_jpl7_fli_Prolog_new_1term_1ref(env::Ptr{Cvoid}, jProlog::jobject)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        rval = _jpl_AllocObject(env, jpl.jTermT_c)
        rval == C_NULL && return C_NULL
        t = PL_new_term_ref(ld)
        t != 0 && setUIntPtrValue(jpl, env, rval, t) && return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_new_1term_1refs
# DIVERGES: (1), (2), (5)
function Java_org_jpl7_fli_Prolog_new_1term_1refs(
    env::Ptr{Cvoid}, jProlog::jobject, jn::jint
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        (jpl_ensure_pvm_init(jpl, env) && jn >= 0) || return C_NULL
        rval = _jpl_AllocObject(env, jpl.jTermT_c)
        rval == C_NULL && return C_NULL
        trefs = PL_new_term_refs(ld, Int(jn))
        setUIntPtrValue(jpl, env, rval, trefs) && return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_next_1solution
# DIVERGES: (1), (2), (4), (5)
function Java_org_jpl7_fli_Prolog_next_1solution(
    env::Ptr{Cvoid}, jProlog::jobject, jqid::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        qid = _jpl_value(getQIDValue(jpl, env, jqid))
        qid === nothing && return jboolean(0)
        return jboolean(PL_next_solution(gd, ld, qid) != 0)
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_open_1query
# DIVERGES: (1), (2), (3), (4), (5). A null or unknown module holder gives no module.
function Java_org_jpl7_fli_Prolog_open_1query(
    env::Ptr{Cvoid}, jProlog::jobject, jmodule::jobject, jflags::jint, jpredicate::jobject,
    jterm0::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        h = _jpl_value(getPointerValue(jpl, env, jmodule))
        m = h === nothing ? nothing : _jpl_object(h)
        p = _jpl_value(getPointerValue(jpl, env, jpredicate))           # checks that jpredicate != NULL
        p === nothing && return C_NULL
        predicate = _jpl_object(p)
        predicate isa procedure || return C_NULL
        term0 = _jpl_value(getTermValue(jpl, env, jterm0))
        term0 === nothing && return C_NULL
        qid = PL_open_query(
            gd, ld, m isa module_t ? m : nothing, reinterpret(UInt32, jflags), predicate,
            term0
        )
        jqid = _jpl_AllocObject(env, jpl.jQidT_c)
        jqid != C_NULL && setUIntPtrValue(jpl, env, jqid, qid) && return jqid
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_predicate
# DIVERGES: (1), (2), (3), (4), (5). `jarity` is the `int` that Prolog.java declares. A null `jmodule` gives
# `PL_pred` no module, where upstream passes `PL_new_module` a null atom.
function Java_org_jpl7_fli_Prolog_predicate(
    env::Ptr{Cvoid}, jProlog::jobject, jname::jobject, jarity::jint, jmodule::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        pname = jni_String_to_atom(jpl, ld, env, jname)     # checks that jname isn't NULL
        (pname === nothing || jarity < 0) && return C_NULL
        func = PL_new_functor(ld, pname, Int(jarity))
        m = nothing
        if jmodule != C_NULL
            mname = jni_String_to_atom(jpl, ld, env, jmodule)
            mname === nothing && return C_NULL
            m = PL_new_module(ld, mname)
        end
        predicate = PL_pred(ld, func, m)
        rval = _jpl_AllocObject(env, jpl.jPredicateT_c)
        rval != C_NULL && setPointerValue(jpl, env, rval, _jpl_handle(predicate)) &&
            return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1float
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_put_1float(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jf::jdouble
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        return jboolean(PL_put_float(ld, term, jf))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1integer
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_put_1integer(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, ji::jlong
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        return jboolean(PL_put_int64(ld, term, Int(ji)))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1integer_1big
# DIVERGES: (1), (2), (4); the characters are released, and a null string is FALSE.
function Java_org_jpl7_fli_Prolog_put_1integer_1big(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jvalue_::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        text = _jpl_GetStringUTFChars(env, jvalue_)
        return jboolean(text !== nothing && PL_chars_to_term(ld, codeunits(text), term))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1rational
# DIVERGES: (1), (2), (4); the characters are released, and a null string is FALSE.
function Java_org_jpl7_fli_Prolog_put_1rational(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jvalue_::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        text = _jpl_GetStringUTFChars(env, jvalue_)
        return jboolean(text !== nothing && PL_chars_to_term(ld, codeunits(text), term))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1nil
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_put_1nil(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        return jboolean(term !== nothing && PL_put_nil(ld, term))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1atom_1chars
# DIVERGES: (1), (2), (4). No `PL_unregister_atom` of the new atom: `jni_String_to_atom` has given its reference back.
function Java_org_jpl7_fli_Prolog_put_1atom_1chars(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, chars::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jboolean(0)
        a = jni_String_to_atom(jpl, ld, env, chars)
        return jboolean(a !== nothing && PL_put_atom(ld, term, a))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1term
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_put_1term(
    env::Ptr{Cvoid}, jProlog::jobject, jterm1::jobject, jterm2::jobject
)::jboolean
    return _jpl_engine_native(jboolean(0)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jboolean(0)
        term1 = _jpl_value(getTermValue(jpl, env, jterm1))
        term1 === nothing && return jboolean(0)
        term2 = _jpl_value(getTermValue(jpl, env, jterm2))
        return jboolean(term2 !== nothing && PL_put_term(ld, term1, term2))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1jref
# DIVERGES: (1), (2), (4). `jni_ensure_jvm` gives the `env` that is used, as upstream's macro assigns it.
function Java_org_jpl7_fli_Prolog_put_1jref(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject, jref::jobject
)::Cvoid
    return _jpl_engine_native(nothing) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return nothing
        env2 = jni_ensure_jvm(jpl)
        env2 == C_NULL && return nothing
        term = _jpl_value(getTermValue(jpl, env2, jterm))
        term === nothing || jni_jobject_to_term(jpl, ld, jref, term, env2)     # assumes term is var
        return nothing
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_put_1variable
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_put_1variable(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject
)::Cvoid
    return _jpl_engine_native(nothing) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return nothing
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing || PL_put_variable(ld, term)
        return nothing
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_term_1type
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_term_1type(
    env::Ptr{Cvoid}, jProlog::jobject, jterm::jobject
)::jint
    return _jpl_engine_native(jint(-1)) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return jint(-1)
        term = _jpl_value(getTermValue(jpl, env, jterm))
        term === nothing && return jint(-1)                 # i.e. when jterm is null
        return jint(PL_term_type(ld, term))
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_unregister_1atom
# DIVERGES: (1), (2), (4), (5).
function Java_org_jpl7_fli_Prolog_unregister_1atom(
    env::Ptr{Cvoid}, jProlog::jobject, jatom::jobject
)::Cvoid
    return _jpl_engine_native(nothing) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return nothing
        a = _jpl_value(getAtomValue(jpl, env, jatom))
        a === nothing || PL_unregister_atom(ld, _atom_value(ld, _jpl_word(a)))
        return nothing
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_open_1foreign_1frame
# DIVERGES: (1), (2)
function Java_org_jpl7_fli_Prolog_open_1foreign_1frame(
    env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    return _jpl_engine_native(C_NULL) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return C_NULL
        rval = _jpl_AllocObject(env, jpl.jFidT_c)           # a frame is opened only if this succeeds
        rval != C_NULL && setUIntPtrValue(jpl, env, rval, PL_open_foreign_frame(ld)) &&
            return rval
        return C_NULL
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_discard_1foreign_1frame
# DIVERGES: (1), (2), (4)
function Java_org_jpl7_fli_Prolog_discard_1foreign_1frame(
    env::Ptr{Cvoid}, jProlog::jobject, jfid::jobject
)::Cvoid
    return _jpl_engine_native(nothing) do jpl, gd, ld
        jpl_ensure_pvm_init(jpl, env) || return nothing
        fid = _jpl_value(getFIDValue(jpl, env, jfid))
        fid === nothing || PL_discard_foreign_frame(ld, fid)
        return nothing
    end
end

#                    ******************************
#                    *     REGISTRATION ROWS      *
#                    ******************************

# ORIGINAL (S13JPL10): difference 1. A row is the Java name, the JNI signature and the maker of the entry's pointer (a
# pointer made when the package is built would not live into the process that runs).
"The rows of this file's natives for RegisterNatives."
const jpl_fli_natives = (
    ("action_abort", "()I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_action_1abort, jint,
            (Ptr{Cvoid}, jobject))),
    ("atom_chars", "(Lorg/jpl7/fli/atom_t;)Ljava/lang/String;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_atom_1chars, jobject,
            (Ptr{Cvoid}, jobject, jobject))),
    ("attach_engine", "(Lorg/jpl7/fli/engine_t;)I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_attach_1engine, jint,
            (Ptr{Cvoid}, jobject, jobject))),
    ("create_engine", "()I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_create_1engine, jint,
            (Ptr{Cvoid}, jobject))),
    ("destroy_engine", "()I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_destroy_1engine, jint,
            (Ptr{Cvoid}, jobject))),
    ("close_query", "(Lorg/jpl7/fli/qid_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_close_1query, Cvoid,
            (Ptr{Cvoid}, jobject, jobject))),
    ("compare", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/term_t;)I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_compare, jint,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("cons_functor_v",
        "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/functor_t;Lorg/jpl7/fli/term_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_cons_1functor_1v, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject, jobject))),
    ("copy_term_ref", "(Lorg/jpl7/fli/term_t;)Lorg/jpl7/fli/term_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_copy_1term_1ref, jobject,
            (Ptr{Cvoid}, jobject, jobject))),
    ("current_query", "()Lorg/jpl7/fli/qid_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_current_1query, jobject,
            (Ptr{Cvoid}, jobject))),
    ("current_engine", "()Lorg/jpl7/fli/engine_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_current_1engine, jobject,
            (Ptr{Cvoid}, jobject))),
    ("current_engine_is_pool", "()Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_current_1engine_1is_1pool, jboolean,
            (Ptr{Cvoid}, jobject))),
    ("exception", "(Lorg/jpl7/fli/qid_t;)Lorg/jpl7/fli/term_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_exception, jobject,
            (Ptr{Cvoid}, jobject, jobject))),
    ("get_arg", "(ILorg/jpl7/fli/term_t;Lorg/jpl7/fli/term_t;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1arg, jboolean,
            (Ptr{Cvoid}, jobject, jint, jobject, jobject))),
    ("get_atom_chars", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1atom_1chars, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_jref_object", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/ObjectHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1jref_1object, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_c_lib_version", "()Ljava/lang/String;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1c_1lib_1version, jobject,
            (Ptr{Cvoid}, jobject))),
    ("get_float", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/DoubleHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1float, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_integer", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/Int64Holder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1integer, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_integer_big", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1integer_1big, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_rational", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1rational, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("get_name_arity",
        "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;Lorg/jpl7/fli/IntHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1name_1arity, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject, jobject))),
    ("get_string_chars", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/StringHolder;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1string_1chars, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("new_atom", "(Ljava/lang/String;)Lorg/jpl7/fli/atom_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_new_1atom, jobject,
            (Ptr{Cvoid}, jobject, jobject))),
    ("new_functor", "(Lorg/jpl7/fli/atom_t;I)Lorg/jpl7/fli/functor_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_new_1functor, jobject,
            (Ptr{Cvoid}, jobject, jobject, jint))),
    ("new_module", "(Lorg/jpl7/fli/atom_t;)Lorg/jpl7/fli/module_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_new_1module, jobject,
            (Ptr{Cvoid}, jobject, jobject))),
    ("new_term_ref", "()Lorg/jpl7/fli/term_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_new_1term_1ref, jobject,
            (Ptr{Cvoid}, jobject))),
    ("new_term_refs", "(I)Lorg/jpl7/fli/term_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_new_1term_1refs, jobject,
            (Ptr{Cvoid}, jobject, jint))),
    ("next_solution", "(Lorg/jpl7/fli/qid_t;)Z",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_next_1solution, jboolean,
            (Ptr{Cvoid}, jobject, jobject))),
    ("open_query",
        "(Lorg/jpl7/fli/module_t;ILorg/jpl7/fli/predicate_t;Lorg/jpl7/fli/term_t;)Lorg/jpl7/fli/qid_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_open_1query, jobject,
            (Ptr{Cvoid}, jobject, jobject, jint, jobject, jobject))),
    ("predicate", "(Ljava/lang/String;ILjava/lang/String;)Lorg/jpl7/fli/predicate_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_predicate, jobject,
            (Ptr{Cvoid}, jobject, jobject, jint, jobject))),
    ("put_float", "(Lorg/jpl7/fli/term_t;D)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1float, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jdouble))),
    ("put_integer", "(Lorg/jpl7/fli/term_t;J)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1integer, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jlong))),
    ("put_integer_big", "(Lorg/jpl7/fli/term_t;Ljava/lang/String;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1integer_1big, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("put_rational", "(Lorg/jpl7/fli/term_t;Ljava/lang/String;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1rational, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("put_nil", "(Lorg/jpl7/fli/term_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1nil, jboolean,
            (Ptr{Cvoid}, jobject, jobject))),
    ("put_atom_chars", "(Lorg/jpl7/fli/term_t;Ljava/lang/String;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1atom_1chars, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("put_term", "(Lorg/jpl7/fli/term_t;Lorg/jpl7/fli/term_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1term, jboolean,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("put_jref", "(Lorg/jpl7/fli/term_t;Ljava/lang/Object;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1jref, Cvoid,
            (Ptr{Cvoid}, jobject, jobject, jobject))),
    ("put_variable", "(Lorg/jpl7/fli/term_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_put_1variable, Cvoid,
            (Ptr{Cvoid}, jobject, jobject))),
    ("term_type", "(Lorg/jpl7/fli/term_t;)I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_term_1type, jint,
            (Ptr{Cvoid}, jobject, jobject))),
    ("unregister_atom", "(Lorg/jpl7/fli/atom_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_unregister_1atom, Cvoid,
            (Ptr{Cvoid}, jobject, jobject))),
    ("open_foreign_frame", "()Lorg/jpl7/fli/fid_t;",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_open_1foreign_1frame, jobject,
            (Ptr{Cvoid}, jobject))),
    ("discard_foreign_frame", "(Lorg/jpl7/fli/fid_t;)V",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_discard_1foreign_1frame, Cvoid,
            (Ptr{Cvoid}, jobject, jobject)))
)
