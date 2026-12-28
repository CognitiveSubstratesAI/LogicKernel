# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL4 (packages/jpl/src/main/c/jpl.c, lines 1482-1851): `jni_init`, the Prolog exceptions made of Java ones, and
# the parameter and buffer predicates.
#
# The differences from upstream, cited by number below (the others are those of jpl.jl):
# (1) `jni_init` creates no atom or functor: they are made where they are used (jpl_types.jl).
# (2) a converter of a term to a JNI value answers the value, or `nothing`, where upstream writes through a pointer.
# (3) the variadic `CallObjectMethod` is the `CallObjectMethodA` slot.
# (4) NOT RUN: no test of this library has been run.

#                    ******************************
#                    *     JNI INITIALISATION     *
#                    ******************************

# ORIGINAL (S13JPL4): the three steps jni_init repeats for a class: find it, make the reference global, drop the local.
"A global reference to the class `name`, or `C_NULL`."
function _jni_init_class(env::Ptr{Cvoid}, name::String)::jobject
    lref = @jni_waits ccall(
        jni_function(env, jni_env_slot.FindClass), jobject, (Ptr{Cvoid}, Cstring), env, name
    )
    lref == C_NULL && return C_NULL
    gref = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        lref
    )
    gref == C_NULL && return C_NULL
    ccall(
        jni_function(env, jni_env_slot.DeleteLocalRef),
        Cvoid,
        (Ptr{Cvoid}, jobject),
        env,
        lref
    )
    return gref
end

# ORIGINAL (S13JPL4): C's `(*env)->GetMethodID` and `(*env)->GetStaticMethodID`, one signature, chosen by `slot`.
"The method `name` of signature `sig` of class `cls`, or `C_NULL`."
function _jni_init_method(
    env::Ptr{Cvoid}, slot::Int, cls::jobject, name::String, sig::String
)::jobject
    return @jni_waits ccall(
        jni_function(env, slot),
        jobject,
        (Ptr{Cvoid}, jobject, Cstring, Cstring),
        env,
        cls,
        name,
        sig
    )
end

# PORT: jpl.c jni_init
# DIVERGES: (1)
"Look up the classes and methods JPL uses; 0, or -8 (no `JNIEnv`), or -7 (a lookup failed). Once, after the JVM."
function jni_init(jpl::jpl_statics)::jint
    env = jni_env(jpl)
    env == C_NULL && return jint(-8)
    virtual_m = jni_env_slot.GetMethodID
    static_m = jni_env_slot.GetStaticMethodID

    (jpl.c_class = _jni_init_class(env, "java/lang/Class")) == C_NULL && return jint(-7)

    (jpl.str_class = _jni_init_class(env, "java/lang/String")) == C_NULL && return jint(-7)
    (
        jpl.c_getName = _jni_init_method(
            env, virtual_m, jpl.c_class, "getName", "()Ljava/lang/String;"
        )
    ) == C_NULL &&
        return jint(-7)

    (jpl.sys_class = _jni_init_class(env, "java/lang/System")) == C_NULL && return jint(-7)
    (
        jpl.sys_ihc = _jni_init_method(
            env, static_m, jpl.sys_class, "identityHashCode", "(Ljava/lang/Object;)I"
        )
    ) ==
    C_NULL && return jint(-7)

    (jpl.term_class = _jni_init_class(env, "org/jpl7/Term")) == C_NULL && return jint(-7)
    (
        jpl.term_getTerm = _jni_init_method(
            env, static_m, jpl.term_class, "getTerm",
            "(Lorg/jpl7/fli/term_t;)Lorg/jpl7/Term;")
    ) == C_NULL &&
        return jint(-7)
    (
        jpl.term_put = _jni_init_method(
            env, virtual_m, jpl.term_class, "put", "(Lorg/jpl7/fli/term_t;)V"
        )
    ) == C_NULL &&
        return jint(-7)
    (
        jpl.term_putTerm = _jni_init_method(
            env, static_m, jpl.term_class, "putTerm",
            "(Ljava/lang/Object;Lorg/jpl7/fli/term_t;)V")
    ) == C_NULL &&
        return jint(-7)

    (jpl.termt_class = _jni_init_class(env, "org/jpl7/fli/term_t")) == C_NULL &&
        return jint(-7)
    return jint(0)
end

#                    ******************************
#                    *   JNI EXCEPTION/ERRORS     *
#                    ******************************

# PORT: jpl.c jni_new_java_exception
"A new term reference to `error(java_exception(<jref>), msg)`, or 0."
function jni_new_java_exception(
    jpl::jpl_statics, ld::PL_local_data{T}, i::jpl_pointer, msg::T
)::term_t where {T}
    av = PL_new_term_refs(ld, 2)
    rc =
        av != 0 && jni_unify_iref(jpl, ld, av + 1, i) &&
        PL_unify_term(
            _query_gd(ld), ld, av + 0,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :error), 2),
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :java_exception), 1),
            PL_TERM, av + 1,
            PL_ATOM, msg
        )
    if rc
        PL_reset_term_refs(ld, av + 1)
        return av + 0
    end
    return term_t(0)
end

# PORT: jpl.c jni_new_jpl_error
"A new term reference to `error(jpl_error(tag), <jref>)`, or 0: an exceptional condition raised within JPL."
function jni_new_jpl_error(
    jpl::jpl_statics, ld::PL_local_data{T}, tag::String, i::jpl_pointer
)::term_t where {T}
    av = PL_new_term_refs(ld, 2)
    rc =
        av != 0 && jni_unify_iref(jpl, ld, av + 1, i) &&
        PL_unify_term(
            _query_gd(ld), ld, av + 0,
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :error), 2),
            PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :jpl_error), 1),
            PL_CHARS, codeunits(tag),
            PL_TERM, av + 1
        )
    if rc
        PL_reset_term_refs(ld, av + 1)
        return av + 0
    end
    return term_t(0)
end

# PORT: jpl.c jni_check_exception
# DIVERGES: (3)
"True if no Java exception is pending; else clear it, raise it as a Prolog exception and answer false."
function jni_check_exception(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}
)::Bool where {T}
    ej = ccall(
        jni_function(env, jni_env_slot.ExceptionOccurred), jobject, (Ptr{Cvoid},), env
    )
    ej == C_NULL && return true
    # clear "exception-pending" state so we can do JNI calls
    ccall(jni_function(env, jni_env_slot.ExceptionClear), Cvoid, (Ptr{Cvoid},), env)
    delete_local = jni_function(env, jni_env_slot.DeleteLocalRef)
    ep = term_t(0)
    c = ccall(
        jni_function(env, jni_env_slot.GetObjectClass),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        ej
    )
    if c != C_NULL                                              # get class of exception
        s = @jni_waits ccall(
            jni_function(env, jni_env_slot.CallObjectMethodA), jobject,
            (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}),
            env, c, jpl.c_getName, C_NULL
        )
        if s != C_NULL                                          # get name of class
            i = jni_object_to_iref(jpl, env, ej)
            if i !== nothing
                msg = jni_String_to_atom(jpl, ld, env, s)
                if msg !== nothing
                    ep = jni_new_java_exception(jpl, ld, i, msg)
                else
                    ep = jni_new_jpl_error(
                        jpl, ld, "FailedToGetUTFCharsOfNameOfClassOfException", i
                    )
                end
            else
                ep = jni_new_jpl_error(jpl, ld, "FailedToConvertExceptionObjectToIref", 0)
            end
            ccall(delete_local, Cvoid, (Ptr{Cvoid}, jobject), env, s)
        else
            ep = jni_new_jpl_error(jpl, ld, "FailedToGetNameOfClassOfException", 0)
        end
        ccall(delete_local, Cvoid, (Ptr{Cvoid}, jobject), env, c)
    else
        ep = jni_new_jpl_error(jpl, ld, "FailedToGetClassOfException", 0)
    end
    return PL_raise_exception(ld, ep)
end

#                    ******************************
#                    * BUFFERS AND PARAM TRANSPUT *
#                    ******************************

# PORT: jpl.c jni_byte_buf_length_to_codes_plc
# DIVERGES: (4) of jpl.jl
"`jni_byte_buf_length_to_codes(+jbuf(Pointer, byte), +Length, -Codes)`: the signed bytes of the buffer."
function jni_byte_buf_length_to_codes_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tbb, tlen, tcs = PL__t0, PL__t0 + 1, PL__t0 + 2
    tl = PL_copy_term_ref(ld, tcs)
    ta = PL_new_term_ref(ld)

    fn = PL_get_functor(ld, tbb)
    (fn !== nothing && fn[2] == 2 && _sym_is(fn[1], :jbuf)) || return FFALSE
    a2 = PL_new_term_ref(ld)
    PL_get_arg(ld, 2, tbb, a2) || return FFALSE
    a = PL_get_atom(ld, a2)
    (a !== nothing && _sym_is(a, :byte)) || return FFALSE
    a1 = PL_new_term_ref(ld)
    PL_get_arg(ld, 1, tbb, a1) || return FFALSE
    ptr = PL_get_pointer(ld, a1)
    ptr === nothing && return FFALSE
    len = PL_get_integer(ld, tlen)
    len === nothing && return FFALSE
    bb = Ptr{jbyte}(ptr % UInt)

    for i in 1:len
        (
            PL_unify_list(ld, tl, ta, tl) &&
            PL_unify_integer(ld, ta, Int(unsafe_load(bb, i)))
        ) || return FFALSE
    end
    return PL_unify_nil(ld, tl) ? FTRUE : FFALSE
end

# ORIGINAL (S13JPL4): C's converters write through the pointer and answer success (difference (2)).
"Store a converted value at `p`; false where the conversion gave `nothing`."
function _jni_store(p::Ptr{Cvoid}, v)::foreign_t
    v === nothing && return FFALSE
    unsafe_store!(Ptr{typeof(v)}(p), v)
    return FTRUE
end

# PORT: jpl.c jni_param_put_plc
# DIVERGES: (2), and (4) of jpl.jl
"`jni_param_put(+Index, +Xput, +Datum, +Buffer)`: convert `Datum` into entry `Index` of the `jvalue` buffer."
function jni_param_put_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    tn, txc, tt, tjvp = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    n = PL_get_integer(ld, tn)                  # index of this method param (0 -> first)
    n === nothing && return FFALSE
    xc = PL_get_integer(ld, txc)                # transput code
    xc === nothing && return FFALSE
    jvp = PL_get_pointer(ld, tjvp)              # param buffer (allocated just for this call)
    jvp === nothing && return FFALSE
    p = Ptr{Cvoid}(jvp % UInt) + n * sizeof(jvalue)     # &jvp[n]

    if xc == JNI_XPUT_BOOLEAN
        return _jni_store(p, jni_term_to_jboolean(jpl, ld, tt))
    elseif xc == JNI_XPUT_BYTE
        return _jni_store(p, jni_term_to_jbyte(jpl, ld, tt))
    elseif xc == JNI_XPUT_CHAR
        return _jni_store(p, jni_term_to_jchar(jpl, ld, tt))
    elseif xc == JNI_XPUT_SHORT
        return _jni_store(p, jni_term_to_jshort(jpl, ld, tt))
    elseif xc == JNI_XPUT_INT
        return _jni_store(p, jni_term_to_jint(jpl, ld, tt))
    elseif xc == JNI_XPUT_LONG
        return _jni_store(p, jni_term_to_jlong(jpl, ld, tt))
    elseif xc == JNI_XPUT_FLOAT
        return _jni_store(p, jni_term_to_jfloat(jpl, ld, tt))
    elseif xc == JNI_XPUT_DOUBLE
        return _jni_store(p, jni_term_to_jdouble(jpl, ld, tt))
    elseif xc == JNI_XPUT_REF
        env = jni_env(jpl)
        env == C_NULL && return FFALSE
        return _jni_store(p, jni_term_to_ref(jpl, ld, tt, env))
    end
    return FFALSE                               # unknown or inappropriate JNI_XPUT_* code
end

# PORT: jpl.c jni_alloc_buffer_plc
# DIVERGES: (4) of jpl.jl
"`jni_alloc_buffer(+Xput, +Length, -Pointer)`: a new C buffer; zero-length ones hold one item."
function jni_alloc_buffer_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    txc, tlen, tbp = PL__t0, PL__t0 + 1, PL__t0 + 2
    xc = PL_get_integer(ld, txc)
    xc === nothing && return FFALSE
    ((xc >= JNI_XPUT_BOOLEAN && xc <= JNI_XPUT_DOUBLE) || xc == JNI_XPUT_JVALUE) ||
        return FFALSE
    len = PL_get_integer(ld, tlen)
    len === nothing && return FFALSE
    len >= 0 || return FFALSE
    bp = Libc.malloc((len == 0 ? 1 : len) * jni_size[xc + 1])   # avoid (unsafe) malloc(0)
    bp == C_NULL && return FFALSE
    PL_unify_pointer(ld, tbp, reinterpret(Int, bp)) && return FTRUE
    Libc.free(bp)
    return FFALSE
end

# PORT: jpl.c jni_free_buffer_plc
# DIVERGES: (4) of jpl.jl
"`jni_free_buffer(+Pointer)`: free a buffer of `jni_alloc_buffer/3`."
function jni_free_buffer_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    bp = PL_get_pointer(ld, PL__t0)
    bp === nothing && return FFALSE
    Libc.free(Ptr{Cvoid}(bp % UInt))
    return FTRUE
end

# PORT: jpl.c jni_fetch_buffer_value_plc
# DIVERGES: (4) of jpl.jl
"`jni_fetch_buffer_value(+Pointer, +Index, -Value, +Xput)`: the item at `Index` (from 0) of the buffer."
function jni_fetch_buffer_value_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    tbp, ti, tv, txc = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    bp = PL_get_pointer(ld, tbp)                # trusted to be valid
    bp === nothing && return FFALSE
    i = PL_get_integer(ld, ti)                  # trusted to be valid
    i === nothing && return FFALSE
    xc = PL_get_integer(ld, txc)                # range-checked by the branches
    xc === nothing && return FFALSE
    p = bp % UInt
    j = i + 1

    ok = if xc == JNI_XPUT_BOOLEAN              # primitive type only
        jni_jboolean_to_term(jpl, ld, unsafe_load(Ptr{jboolean}(p), j), tv)
    elseif xc == JNI_XPUT_CHAR
        PL_unify_integer(ld, tv, Int(unsafe_load(Ptr{jchar}(p), j)))
    elseif xc == JNI_XPUT_BYTE
        PL_unify_integer(ld, tv, Int(unsafe_load(Ptr{jbyte}(p), j)))
    elseif xc == JNI_XPUT_SHORT
        PL_unify_integer(ld, tv, Int(unsafe_load(Ptr{jshort}(p), j)))
    elseif xc == JNI_XPUT_INT
        PL_unify_integer(ld, tv, Int(unsafe_load(Ptr{jint}(p), j)))
    elseif xc == JNI_XPUT_LONG
        PL_unify_int64(ld, tv, Int(unsafe_load(Ptr{jlong}(p), j)))
    elseif xc == JNI_XPUT_FLOAT
        PL_unify_float(ld, tv, Float64(unsafe_load(Ptr{jfloat}(p), j)))
    elseif xc == JNI_XPUT_DOUBLE
        PL_unify_float(ld, tv, unsafe_load(Ptr{jdouble}(p), j))
    else
        false
    end
    return ok ? FTRUE : FFALSE
end

# PORT: jpl.c jni_stash_buffer_value_plc
# DIVERGES: (2), and (4) of jpl.jl
"`jni_stash_buffer_value(+Pointer, +Index, +Datum, +Xput)`: convert `Datum` into item `Index` of the buffer."
function jni_stash_buffer_value_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    tbp, ti, tv, txc = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3
    bp = PL_get_pointer(ld, tbp)
    bp === nothing && return FFALSE
    idx = PL_get_integer(ld, ti)
    idx === nothing && return FFALSE
    xc = PL_get_integer(ld, txc)
    xc === nothing && return FFALSE
    base = Ptr{Cvoid}(bp % UInt)

    if xc == JNI_XPUT_BOOLEAN
        return _jni_store(base + idx * sizeof(jboolean), jni_term_to_jboolean(jpl, ld, tv))
    elseif xc == JNI_XPUT_CHAR
        return _jni_store(base + idx * sizeof(jchar), jni_term_to_jchar(jpl, ld, tv))
    elseif xc == JNI_XPUT_BYTE
        return _jni_store(base + idx * sizeof(jbyte), jni_term_to_jbyte(jpl, ld, tv))
    elseif xc == JNI_XPUT_SHORT
        return _jni_store(base + idx * sizeof(jshort), jni_term_to_jshort(jpl, ld, tv))
    elseif xc == JNI_XPUT_INT
        return _jni_store(base + idx * sizeof(jint), jni_term_to_jint(jpl, ld, tv))
    elseif xc == JNI_XPUT_LONG
        return _jni_store(base + idx * sizeof(jlong), jni_term_to_jlong(jpl, ld, tv))
    elseif xc == JNI_XPUT_FLOAT
        return _jni_store(base + idx * sizeof(jfloat), jni_term_to_jfloat(jpl, ld, tv))
    elseif xc == JNI_XPUT_DOUBLE
        return _jni_store(base + idx * sizeof(jdouble), jni_term_to_jdouble(jpl, ld, tv))
    end
    return FFALSE
end
