# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL11 (packages/jpl/src/main/c/jpl.c, lines 4591-4856, and the option predicates and `jpl_get_syntax` of lines
# 4857-4960): `thread_self`, JPL's pool of Prolog engines, the two Term/JRef predicates and the JVM option predicates.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM is reached by `ccall` through the function table of its `JNIEnv`.
# (2) the C statics are one `jpl_statics` record per kernel, the first argument of the functions that need them; an engine
#     is an argument where a function touches terms.
# (3) the functions Java calls (`Java_org_jpl7_fli_Prolog_*`) are Julia functions, to be registered as `@cfunction`
#     entries with `RegisterNatives`; this file registers none.
# (4) the fixed-arity predicates use the varargs convention.
# (5) the `DEBUG()` messages are not written.
# (6) an engine is a Julia object: the pool holds the objects and Java's `engine_t` holds its handle number (`_jpl_handle`). The main
#     engine is the pool's first entry, and it is the engine new pool engines copy.
# (7) `LOCK_ENGINES`, `engines_cond` and `engines_mutex` are the one `Threads.Condition` `jpl.engines_cond`.
# (8) `jvm_dia == NULL` (the JVM has been started) is read as `jvm_aia !== nothing`: jni_create_jvm_c sets both.
# (9) NOT RUN: no test of this file has been run.

#                    ******************************
#                    *   ENGINE POOL AND THREADS  *
#                    ******************************

# PORT: jpl.c Java_org_jpl7_fli_Prolog_thread_1self
# DIVERGES: (2), (3)
"`org.jpl7.fli.Prolog.thread_self()`: the Prolog thread id of the calling thread, -2 when Prolog cannot be initialised."
function Java_org_jpl7_fli_Prolog_thread_1self(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jint
    if jpl_ensure_pvm_init(jpl, env)
        return jint(PL_thread_self())
    else
        return jint(-2)
    end
end

# PORT: jpl.c create_pool_engines
# DIVERGES: (2), (6); upstream answers -1 when malloc fails, a Julia array that cannot grow throws.
"Make the engine pool, the current engine as its first entry; 0, or -2 when an initial engine cannot be created."
function create_pool_engines(jpl::jpl_statics)::Int
    jpl.engines_allocated = JPL_MAX_POOL_ENGINES
    resize!(jpl.engines, jpl.engines_allocated)
    fill!(jpl.engines, nothing)

    current = PL_current_engine()
    jpl.engines[1] = current                        # PL_set_engine(PL_ENGINE_CURRENT, &engines[0]);

    for i in 2:JPL_INITIAL_POOL_ENGINES
        current === nothing && return -2
        e = PL_create_engine(current)
        e === nothing && return -2
        jpl.engines[i] = e
    end
    return 0
end

# ORIGINAL (S13JPL11): the body of upstream's locked loop, so that the lock is released on every way out.
"The pool engine the calling task was attached to, waiting while all are in use; `nothing` on failure."
function _attach_a_pool_engine(jpl::jpl_statics)::Union{Nothing, AbstractLocalData}
    lock(jpl.engines_cond)                          # LOCK_ENGINES();
    try
        while true
            for i in 1:(jpl.engines_allocated)
                e = jpl.engines[i]
                e === nothing && continue

                rc, _ = _set_engine(e)
                rc == PL_ENGINE_SET && return e
                rc != PL_ENGINE_INUSE && return nothing     # bad engine status
            end

            created = false
            for i in 1:(jpl.engines_allocated)
                jpl.engines[i] === nothing || continue
                main = jpl.engines[1]
                # A dynamic call: `main` has no term type here, and a direct call would infer the kernel without it.
                e = if main === nothing
                    nothing
                else
                    Base.invokelatest(
                        PL_create_engine, main
                    )::Union{Nothing, AbstractLocalData}
                end
                if e === nothing
                    main === nothing ||
                        Sdprintf(
                            Serror(main)::IOSTREAM,
                            "JPL: Failed to create engine %d\n",
                            i - 1
                        )
                    return nothing
                end
                jpl.engines[i] = e
                created = true
                break                               # goto try_again;
            end
            created || wait(jpl.engines_cond)       # pthread_cond_wait(&engines_cond, &engines_mutex);
        end
    finally
        unlock(jpl.engines_cond)                    # UNLOCK_ENGINES();
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_attach_1pool_1engine
# DIVERGES: (2), (3), (6), (7)
"`org.jpl7.fli.Prolog.attach_pool_engine()`: attach the calling thread to a pool engine and return its `engine_t`."
function Java_org_jpl7_fli_Prolog_attach_1pool_1engine(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jobject
    jpl_ensure_pvm_init(jpl, env) || return C_NULL  # FIXME: throw exception

    e = _attach_a_pool_engine(jpl)
    e === nothing && return C_NULL

    rval = @jni_waits ccall(
        jni_function(env, jni_env_slot.AllocObject), jobject, (Ptr{Cvoid}, jobject), env,
        jpl.jEngineT_c
    )
    if rval != C_NULL
        setPointerValue(jpl, env, rval, Base.invokelatest(_jpl_handle, e)::Int)
        return rval
    end

    _set_engine(nothing)                            # PL_set_engine(NULL, NULL);
    return C_NULL
end

# PORT: jpl.c pool_engine_id
# DIVERGES: (2), (6)
"The pool index (0+) of the engine `e`, else -1."
function pool_engine_id(jpl::jpl_statics, e::Union{Nothing, AbstractLocalData})::Int
    for i in 1:(jpl.engines_allocated)
        if jpl.engines[i] !== nothing && jpl.engines[i] === e
            return i - 1
        end
    end
    return -1                                       # no current pool engine
end

# PORT: jpl.c current_pool_engine_handle
# DIVERGES: (2); the handle is the second value of the answer (upstream writes it into `e`).
"The pool index (0+) of the attached engine, else -1, and the engine."
function current_pool_engine_handle(
    jpl::jpl_statics
)::Tuple{Int, Union{Nothing, AbstractLocalData}}
    e = PL_current_engine()                         # PL_set_engine(PL_ENGINE_CURRENT, e);
    return (pool_engine_id(jpl, e), e)
end

# PORT: jpl.c current_pool_engine
# DIVERGES: (2)
"The pool index (0+) of the attached engine, else -1."
current_pool_engine(jpl::jpl_statics)::Int = current_pool_engine_handle(jpl)[1]

# PORT: jpl.c Java_org_jpl7_fli_Prolog_pool_1engine_1id
# DIVERGES: (2), (3), (6)
"`org.jpl7.fli.Prolog.pool_engine_id(engine_t)`: the pool index, -1 for none, -2 without Prolog, -3 for a null holder."
function Java_org_jpl7_fli_Prolog_pool_1engine_1id(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject, jengine::jobject
)::jint
    jpl_ensure_pvm_init(jpl, env) || return jint(-2)    # libpl could not be initialised
    ok, p = getPointerValue(jpl, env, jengine)          # checks jengine isn't null
    ok || return jint(-3)                               # null engine holder
    for i in 1:(jpl.engines_allocated)
        e = jpl.engines[i]
        e !== nothing && e === _jpl_object(p) && return jint(i - 1)
    end
    return jint(-1)
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_release_1pool_1engine
# DIVERGES: (2), (3), (7)
"`org.jpl7.fli.Prolog.release_pool_engine()`: detach a pool engine other than the first; its index, -1 or -2."
function Java_org_jpl7_fli_Prolog_release_1pool_1engine(
    jpl::jpl_statics, env::Ptr{Cvoid}, jProlog::jobject
)::jint
    # Detach our engine, making it available to the pool; signal the condition variable as there may be
    # threads waiting for an engine.
    if jpl_ensure_pvm_init(jpl, env)
        i, _ = current_pool_engine_handle(jpl)
        if i > 0
            lock(jpl.engines_cond)                  # LOCK_ENGINES();
            try
                _set_engine(nothing)                # PL_set_engine(NULL, NULL);
                notify(jpl.engines_cond; all=false) # alert waiters
            finally
                unlock(jpl.engines_cond)            # UNLOCK_ENGINES();
            end
        end
        return jint(i)
    else
        return jint(-2)
    end
end

#                    ******************************
#                    *        TERM <-> JREF       *
#                    ******************************

# PORT: jpl.c jni_term_to_jref_plc
# DIVERGES: (1), (2), (4)
"`jni_term_to_jref(+Term, -JRef)`: a JRef to an `org.jpl7.Term` instance which represents the term."
function jni_term_to_jref_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tref1 = PL__t0                                  # +term: AnyPrologTerm
    tref2 = PL__t0 + 1                              # -term: JRef
    jpl = _query_gd(ld).jpl

    env = jni_ensure_jvm(jpl)                       # untypically...
    env == C_NULL && return FFALSE
    jpl_ensure_pvm_init(jpl, env) || return FFALSE  # ...this requires both inits
    term1 = @jni_waits ccall(
        jni_function(env, jni_env_slot.AllocObject), jobject, (Ptr{Cvoid}, jobject), env,
        jpl.termt_class
    )
    term1 == C_NULL && return FFALSE
    # requires jLongHolderValue_f to be initialised
    setUIntPtrValue(jpl, env, term1, UInt(tref1)) || return FFALSE
    args = UInt64[UInt64(UInt(term1))]
    j = @jni_waits ccall(
        jni_function(env, jni_env_slot.CallStaticObjectMethodA),
        jobject,
        (Ptr{Cvoid}, jobject, jobject, Ptr{UInt64}),
        env, jpl.term_class, jpl.term_getTerm, args
    )
    return if jni_jobject_to_term(jpl, ld, j, tref2, env) &&
        jni_check_exception(jpl, ld, env)
        FTRUE
    else
        FFALSE
    end
end

# PORT: jpl.c jni_jobject_to_term_byval
# DIVERGES: (1), (2)
"Put into `term` the term `jobj`, an instance of a subclass of `org.jpl7.Term`, represents."
function jni_jobject_to_term_byval(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, jobj::jobject, term::term_t
)::Bool where {T}
    # termt: a temporary instance of org.jpl7.fli.term_t (i.e. a "term holder")
    termt = @jni_waits ccall(
        jni_function(env, jni_env_slot.AllocObject), jobject, (Ptr{Cvoid}, jobject), env,
        jpl.termt_class
    )
    termt == C_NULL && return false
    # requires jLongHolderValue_f to be initialised
    setUIntPtrValue(jpl, env, termt, UInt(term)) || return false
    args = UInt64[UInt64(UInt(jobj)), UInt64(UInt(termt))]
    @jni_waits ccall(
        jni_function(env, jni_env_slot.CallStaticVoidMethodA),
        Cvoid,
        (Ptr{Cvoid}, jobject, jobject, Ptr{UInt64}),
        env, jpl.term_class, jpl.term_putTerm, args
    )
    return jni_check_exception(jpl, ld, env)
end

# PORT: jpl.c jni_jref_to_term_plc
# DIVERGES: (2), (4); the blob test upstream writes here is `jni_tag_to_iref`'s, which is called.
"`jni_jref_to_term(+JRef, -Term)`: the term the `org.jpl7.Term` instance `JRef` refers to represents."
function jni_jref_to_term_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jref = PL__t0                                   # +term: JRef to a org.jpl7.Term instance
    termIn = PL__t0 + 1                             # -term: term as represented by the JRef
    jpl = _query_gd(ld).jpl
    term = PL_new_term_ref(ld)                      # jni_jobject_to_term_byval() will *put* the term here

    env = jni_ensure_jvm(jpl)                       # untypically...
    env == C_NULL && return FFALSE
    jpl_ensure_pvm_init(jpl, env) || return FFALSE  # ...this requires both inits
    a = PL_get_atom(ld, jref)
    a === nothing && return FFALSE
    iref = jni_tag_to_iref(jpl, ld, a)
    iref === nothing && return FFALSE
    jni_jobject_to_term_byval(jpl, ld, env, jobject(iref), term) || return FFALSE
    # attempt to unify the 2nd arg with the newly constructed term
    return PL_unify(ld, termIn, term) ? FTRUE : FFALSE
end

#                    ******************************
#                    *         JVM OPTIONS        *
#                    ******************************

# PORT: jpl.c jni_get_jvm_opts
# DIVERGES: (2); `nothing` is upstream's NULL array.
"Unify `args` with the list of the option atoms `jvm_xia`; false for `nothing`."
function jni_get_jvm_opts(
    ld::PL_local_data{T}, args::term_t, jvm_xia::Union{Nothing, Vector{String}}
)::foreign_t where {T}
    if jvm_xia === nothing
        return FFALSE
    else
        tail = PL_copy_term_ref(ld, args)
        tp = PL_new_term_ref(ld)

        for opt in jvm_xia
            if !PL_unify_list(ld, tail, tp, tail) ||
                !PL_unify_atom_chars(ld, tp, codeunits(opt))
                return FFALSE
            end
        end

        return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
    end
end

# PORT: jpl.c jni_set_default_jvm_opts_plc
# DIVERGES: (2), (4), (8); the array is emptied and filled, there is no memory to allocate or free.
"`jni_set_default_jvm_opts(+N, +Options)`: the default JVM options; false when the JVM is already started."
function jni_set_default_jvm_opts_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tn = PL__t0                                     # +integer: the qty of options
    args = PL__t0 + 1                               # +list(atom)
    jpl = _query_gd(ld).jpl

    jpl.jvm_aia === nothing || return FFALSE        # JVM is already started
    PL_get_integer(ld, tn) === nothing && return FFALSE     # arg is not an integer
    empty!(jpl.jvm_dia)
    head = PL_new_term_ref(ld)                      # variable for the elements
    list = PL_copy_term_ref(ld, args)               # copy as we need to write
    while PL_get_list(ld, list, head, list)
        s = PL_get_atom_chars(ld, head)
        s === nothing && return FFALSE
        push!(jpl.jvm_dia, String(s[1:_c_strlen(s)]))       # strdup(s)
    end
    return PL_get_nil(ld, list) ? FTRUE : FFALSE    # succeed iff list is proper
end

# PORT: jpl.c jni_get_default_jvm_opts_plc
# DIVERGES: (2), (4), (8)
"`jni_get_default_jvm_opts(-Options)`: the default JVM options; false once the JVM is started."
function jni_get_default_jvm_opts_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    return jni_get_jvm_opts(ld, PL__t0, jpl.jvm_aia === nothing ? jpl.jvm_dia : nothing)
end

# PORT: jpl.c jni_get_actual_jvm_opts_plc
# DIVERGES: (2), (4)
"`jni_get_actual_jvm_opts(-Options)`: the options the JVM was started with; false before that."
function jni_get_actual_jvm_opts_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return jni_get_jvm_opts(ld, PL__t0, _query_gd(ld).jpl.jvm_aia)
end

# PORT: jpl.c jpl_get_syntax
# DIVERGES: (2)
"Whether `[]` is the atom '[]' (`JPL_SYNTAX_TRADITIONAL`) or not (`JPL_SYNTAX_MODERN`), found once."
function jpl_get_syntax(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Int where {T}
    if jpl.jpl_syntax == JPL_SYNTAX_UNDEFINED && jpl_ensure_pvm_init(jpl, env)
        jpl.jpl_syntax =
            if ld.atom_nil_w == _atom_word!(ld, PL_new_atom(ld, codeunits("[]")))    # ATOM_nil == PL_new_atom("[]")
                JPL_SYNTAX_TRADITIONAL
            else
                JPL_SYNTAX_MODERN
            end
    end
    return jpl.jpl_syntax
end

#                    ******************************
#                    *         REGISTRATION       *
#                    ******************************

# ORIGINAL (S13JPL12): difference 3; the entries of this file's natives, which have the statics and the database to find.
function _jpl_thread_self_entry(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_native(env, jint(-2)) do ldmain
        Java_org_jpl7_fli_Prolog_thread_1self(_query_gd(ldmain).jpl, env, jProlog)
    end
end

# ORIGINAL (S13JPL12): as above.
function _jpl_attach_pool_engine_entry(env::Ptr{Cvoid}, jProlog::jobject)::jobject
    return _jpl_native(env, C_NULL) do ldmain
        Java_org_jpl7_fli_Prolog_attach_1pool_1engine(_query_gd(ldmain).jpl, env, jProlog)
    end
end

# ORIGINAL (S13JPL12): as above.
function _jpl_release_pool_engine_entry(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_native(env, jint(-2)) do ldmain
        Java_org_jpl7_fli_Prolog_release_1pool_1engine(_query_gd(ldmain).jpl, env, jProlog)
    end
end

# PORT: jpl.c Java_org_jpl7_fli_Prolog_get_1syntax
# DIVERGES: (2), (3)
"`org.jpl7.fli.Prolog.get_syntax()`: `jpl_get_syntax` with the main engine."
function Java_org_jpl7_fli_Prolog_get_1syntax(env::Ptr{Cvoid}, jProlog::jobject)::jint
    return _jpl_native(env, jint(JPL_SYNTAX_UNDEFINED)) do ldmain
        jint(jpl_get_syntax(_query_gd(ldmain).jpl, ldmain, env))
    end
end

# ORIGINAL (S13JPL12): difference 3. `pool_engine_id` is exported by jpl.c but Prolog.java declares no such native, and
# RegisterNatives refuses a name the class does not declare: it has no row.
"The rows of this file's natives for RegisterNatives."
const jpl_pool_natives = (
    ("thread_self", "()I",
        () -> @cfunction(_jpl_thread_self_entry, jint, (Ptr{Cvoid}, jobject))),
    ("attach_pool_engine", "()Lorg/jpl7/fli/engine_t;",
        () -> @cfunction(_jpl_attach_pool_engine_entry, jobject, (Ptr{Cvoid}, jobject))),
    ("release_pool_engine", "()I",
        () -> @cfunction(_jpl_release_pool_engine_entry, jint, (Ptr{Cvoid}, jobject))),
    ("get_syntax", "()I",
        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1syntax, jint, (Ptr{Cvoid}, jobject))
    )
)
