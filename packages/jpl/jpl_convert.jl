# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ f225c2a78bc6
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL2 (packages/jpl/src/main/c/jpl.c, lines 548-1033): the conversions between Prolog terms and JNI values.
#
# The differences from upstream, cited by number below:
# (1) the JVM is reached by `ccall` through the function table of the `JNIEnv`.
# (2) `jpl` (the C statics) is the first argument of every function, `ld` the second of those that touch terms.
# (3) an out-parameter is the result: the value, or `nothing` where the C answers FALSE.
# (4) an atom or functor static is made where it is used; an atom is compared as the term type's symbol.
# (5) NOT RUN: no test of this file has been run.

# PORT: jpl.c JPL_CACHE_TYPE_OF_REF
const JPL_CACHE_TYPE_OF_REF = false

#                    ******************************
#                    *       PROLOG -> JAVA       *
#                    ******************************

# PORT: jpl.c jni_term_to_jboolean
# DIVERGES: (2), (3), (4).
"`@(false)` or `@(true)` as a `jboolean`."
function jni_term_to_jboolean(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jboolean} where {T}
    if PL_is_functor(ld, t, mk_sym(T, Symbol("@")), 1)
        a1 = PL_new_term_ref(ld)
        if PL_get_arg(ld, 1, t, a1)
            a = PL_get_atom(ld, a1)
            if a !== nothing
                _sym_is(a, Symbol("false")) && return jboolean(0)
                _sym_is(a, Symbol("true")) && return jboolean(1)
            end
        end
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jchar
# DIVERGES: (2), (3).
"An integer in the range of `jchar`."
function jni_term_to_jchar(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jchar} where {T}
    i = PL_get_integer(ld, t)
    if i !== nothing && i >= JNI_MIN_JCHAR && i <= JNI_MAX_JCHAR
        return i % jchar
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jbyte
# DIVERGES: (2), (3).
"An integer in the range of `jbyte`."
function jni_term_to_jbyte(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jbyte} where {T}
    i = PL_get_integer(ld, t)
    if i !== nothing && i >= JNI_MIN_JBYTE && i <= JNI_MAX_JBYTE
        return i % jbyte
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jshort
# DIVERGES: (2), (3).
"An integer in the range of `jshort`."
function jni_term_to_jshort(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jshort} where {T}
    i = PL_get_integer(ld, t)
    if i !== nothing && i >= JNI_MIN_JSHORT && i <= JNI_MAX_JSHORT
        return i % jshort
    end
    return nothing
end

# `jint` is always 32 bits.

# PORT: jpl.c jni_term_to_jint
# DIVERGES: (2), (3).
"An integer that fits a C `int`, as a `jint`."
function jni_term_to_jint(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jint} where {T}
    i = PL_get_integer(ld, t)
    return i === nothing ? nothing : i % jint
end

# PORT: jpl.c jni_term_to_jsize
# DIVERGES: (2), (3).
"An integer that fits a C `int`, as a `jsize`."
function jni_term_to_jsize(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jsize} where {T}
    i = PL_get_integer(ld, t)
    return i === nothing ? nothing : i % jsize
end

# PORT: jpl.c jni_term_to_non_neg_jsize
# DIVERGES: (2), (3).
"A non-negative machine integer, truncated to `jsize` as upstream's cast does."
function jni_term_to_non_neg_jsize(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jsize} where {T}
    i = PL_get_intptr(ld, t)
    if i !== nothing && i >= 0
        return i % jsize
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jlong
# DIVERGES: (2), (3).
"An integer that fits 64 bits."
function jni_term_to_jlong(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jlong} where {T}
    return PL_get_int64(ld, t)
end

# PORT: jpl.c jni_term_to_jfloat
# DIVERGES: (2), (3).
"A number that `PL_get_float` or `PL_get_int64` reads, as a `jfloat`."
function jni_term_to_jfloat(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jfloat} where {T}
    d = PL_get_float(ld, t)
    d === nothing || return jfloat(d)
    i64 = PL_get_int64(ld, t)
    i64 === nothing || return jfloat(i64)
    return nothing
end

# PORT: jpl.c jni_term_to_jdouble
# DIVERGES: (2), (3).
"A number that `PL_get_float` or `PL_get_int64` reads, as a `jdouble`."
function jni_term_to_jdouble(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, jdouble} where {T}
    d = PL_get_float(ld, t)
    d === nothing || return jdouble(d)
    i64 = PL_get_int64(ld, t)
    i64 === nothing || return jdouble(i64)
    return nothing
end

# PORT: jpl.c jni_term_to_jfieldID
# DIVERGES: (2), (3), (4).
"The pointer of a term `jfieldID(Pointer)`."
function jni_term_to_jfieldID(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :jfieldID), 1)
        a1 = PL_new_term_ref(ld)
        if PL_get_arg(ld, 1, t, a1)
            p = PL_get_pointer(ld, a1)
            p === nothing || return Ptr{Cvoid}(p % UInt)
        end
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jmethodID
# DIVERGES: (2), (3), (4).
"The pointer of a term `jmethodID(Pointer)`."
function jni_term_to_jmethodID(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{Cvoid}} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :jmethodID), 1)
        a1 = PL_new_term_ref(ld)
        if PL_get_arg(ld, 1, t, a1)
            p = PL_get_pointer(ld, a1)
            p === nothing || return Ptr{Cvoid}(p % UInt)
        end
    end
    return nothing
end

# PORT: jpl.c jni_term_to_ref
# DIVERGES: (2), (3), (4). `PL_get_blob` answers the atom's data and type at once (upstream `PL_get_atom` then
# `PL_blob_data`); the data of a `jref_blob` are the bytes of the `jpl_pointer`.
"A `<jref>` blob, a text atom (as a new `java.lang.String`) or `@(null)` as a JNI object; `C_NULL` is Java's null."
function jni_term_to_ref(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    a = PL_get_atom(ld, t)
    if a !== nothing
        b = PL_get_blob(ld, t)
        if b !== nothing && b[3] === jref_blob
            return jobject(only(reinterpret(jpl_pointer, b[1])) % UInt)     # <jref>(0x1234560)
        end
        return jni_atom_to_String(jpl, ld, env, a)
    end
    if PL_is_functor(ld, t, mk_sym(T, Symbol("@")), 1)
        a1 = PL_new_term_ref(ld)
        if a1 != 0 && PL_get_arg(ld, 1, t, a1)
            n = PL_get_atom(ld, a1)
            n !== nothing && _sym_is(n, :null) && return C_NULL          # @(null) -> 0
        end
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jobject
# DIVERGES: (2), (3).
"A reference to a non-null Java object."
function jni_term_to_jobject(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    j2 = jni_term_to_ref(jpl, ld, t, env)
    return j2 === nothing || j2 == C_NULL ? nothing : j2
end

# PORT: jpl.c jni_term_to_jclass
# DIVERGES: (2), (3).
"A reference to a non-null Java class."
function jni_term_to_jclass(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    j2 = jni_term_to_ref(jpl, ld, t, env)
    return j2 === nothing || j2 == C_NULL ? nothing : j2
end

# PORT: jpl.c jni_term_to_non_array_jclass
# DIVERGES: (2), (3).
"A reference to a non-null Java class."
function jni_term_to_non_array_jclass(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
)::Union{Nothing, jobject} where {T}
    j2 = jni_term_to_ref(jpl, ld, t, env)
    return j2 === nothing || j2 == C_NULL ? nothing : j2
end

# PORT: jpl.c jni_term_to_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java array; null is let through."
jni_term_to_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_object_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java object array; null is let through."
jni_term_to_object_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_boolean_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java boolean array; null is let through."
jni_term_to_boolean_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_byte_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java byte array; null is let through."
jni_term_to_byte_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_char_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java char array; null is let through."
jni_term_to_char_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_short_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java short array; null is let through."
jni_term_to_short_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_int_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java int array; null is let through."
jni_term_to_int_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_long_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java long array; null is let through."
jni_term_to_long_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_float_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java float array; null is let through."
jni_term_to_float_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_double_jarray
# DIVERGES: (2), (3).
"A reference taken as a Java double array; null is let through."
jni_term_to_double_jarray(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, env::Ptr{Cvoid}
) where {T} =
    jni_term_to_ref(jpl, ld, t, env)

# PORT: jpl.c jni_term_to_jbuf
# DIVERGES: (2), (3), (4).
"The address in a term `jbuf(Pointer, type)`."
function jni_term_to_jbuf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, type::T
)::Union{Nothing, UInt} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :jbuf), 2)
        a = PL_new_term_ref(ld)
        if a != 0
            _PL_get_arg(ld, 2, t, a)
            tp = PL_get_atom(ld, a)
            if tp !== nothing && compareStandard(tp, type, true) == CMP_EQUAL
                _PL_get_arg(ld, 1, t, a)
                p = PL_get_pointer(ld, a)
                return p === nothing ? nothing : p % UInt
            end
        end
    end
    return nothing
end

# PORT: jpl.c jni_term_to_jboolean_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, boolean)`."
function jni_term_to_jboolean_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jboolean}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :boolean))
    return p === nothing ? nothing : Ptr{jboolean}(p)
end

# PORT: jpl.c jni_term_to_jbyte_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, byte)`."
function jni_term_to_jbyte_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jbyte}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :byte))
    return p === nothing ? nothing : Ptr{jbyte}(p)
end

# PORT: jpl.c jni_term_to_jchar_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, char)`."
function jni_term_to_jchar_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jchar}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :char))
    return p === nothing ? nothing : Ptr{jchar}(p)
end

# PORT: jpl.c jni_term_to_jshort_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, short)`."
function jni_term_to_jshort_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jshort}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :short))
    return p === nothing ? nothing : Ptr{jshort}(p)
end

# PORT: jpl.c jni_term_to_jint_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, int)`."
function jni_term_to_jint_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jint}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :int))
    return p === nothing ? nothing : Ptr{jint}(p)
end

# PORT: jpl.c jni_term_to_jlong_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, long)`."
function jni_term_to_jlong_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jlong}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :long))
    return p === nothing ? nothing : Ptr{jlong}(p)
end

# PORT: jpl.c jni_term_to_jfloat_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, float)`."
function jni_term_to_jfloat_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jfloat}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :float))
    return p === nothing ? nothing : Ptr{jfloat}(p)
end

# PORT: jpl.c jni_term_to_jdouble_buf
# DIVERGES: (2), (3).
"The address in a `jbuf(Pointer, double)`."
function jni_term_to_jdouble_buf(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jdouble}} where {T}
    p = jni_term_to_jbuf(jpl, ld, t, mk_sym(T, :double))
    return p === nothing ? nothing : Ptr{jdouble}(p)
end

# PORT: jpl.c jni_term_to_charP
# DIVERGES: (2), (3). The C's `char *` is read up to its first 0; the answer is a copy without the 0 (`String(v)` empties the vector it takes,
# which must not be the atom's own).
"The characters of an atom."
function jni_term_to_charP(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Vector{UInt8}} where {T}
    s = PL_get_atom_chars(ld, t)
    s === nothing && return nothing
    return s[1:_c_strlen(s)]
end

# PORT: jpl.c jni_term_to_pointer
# DIVERGES: (2), (3).
"An integer as the address of a `jvalue`."
function jni_term_to_pointer(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Ptr{jvalue}} where {T}
    p = PL_get_pointer(ld, t)
    return p === nothing ? nothing : Ptr{jvalue}(p % UInt)
end

#                    ******************************
#                    *       JAVA -> PROLOG       *
#                    ******************************

# PORT: jpl.c jni_jboolean_to_term
# DIVERGES: (2), (4).
"Unify `t` with `@(true)` or `@(false)`."
function jni_jboolean_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jb::jboolean, t::term_t
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t, PL_FUNCTOR_CHARS, codeunits("@"), 1,
        PL_CHARS, codeunits(jb != 0 ? "true" : "false")
    )
end

# PORT: jpl.c jni_jchar_to_term
# DIVERGES: (2).
"Unify `t` with the `jchar` `jch`."
function jni_jchar_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jch::jchar, t::term_t
)::Bool where {T}
    return PL_unify_integer(ld, t, Int(jch))
end

# PORT: jpl.c jni_jbyte_to_term
# DIVERGES: (2).
"Unify `t` with the `jbyte` `jb`."
function jni_jbyte_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jb::jbyte, t::term_t
)::Bool where {T}
    return PL_unify_integer(ld, t, Int(jb))
end

# PORT: jpl.c jni_jshort_to_term
# DIVERGES: (2).
"Unify `t` with the `jshort` `js`."
function jni_jshort_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, js::jshort, t::term_t
)::Bool where {T}
    return PL_unify_integer(ld, t, Int(js))
end

# PORT: jpl.c jni_jint_to_term
# DIVERGES: (2).
"Unify `t` with the `jint` `ji`."
function jni_jint_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, ji::jint, t::term_t
)::Bool where {T}
    return PL_unify_integer(ld, t, Int(ji))
end

# PORT: jpl.c jni_jlong_to_term
# DIVERGES: (2).
"Unify `t` with the `jlong` `jl`."
function jni_jlong_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jl::jlong, t::term_t
)::Bool where {T}
    return PL_unify_int64(ld, t, Int(jl))
end

# PORT: jpl.c jni_jfloat_to_term
# DIVERGES: (2).
"Unify `t` with the `jfloat` `jf`."
function jni_jfloat_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jf::jfloat, t::term_t
)::Bool where {T}
    return PL_unify_float(ld, t, Float64(jf))
end

# PORT: jpl.c jni_jdouble_to_term
# DIVERGES: (2).
"Unify `t` with the `jdouble` `jd`."
function jni_jdouble_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jd::jdouble, t::term_t
)::Bool where {T}
    return PL_unify_float(ld, t, Float64(jd))
end

# PORT: jpl.c jni_jfieldID_to_term
# DIVERGES: (2), (4).
"Unify `t` with `jfieldID(Pointer)`."
function jni_jfieldID_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jf::Ptr{Cvoid}, t::term_t
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t, PL_FUNCTOR_CHARS, codeunits("jfieldID"), 1, PL_POINTER,
        UInt(jf) % Int
    )
end

# PORT: jpl.c jni_jmethodID_to_term
# DIVERGES: (2), (4).
"Unify `t` with `jmethodID(Pointer)`."
function jni_jmethodID_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, jm::Ptr{Cvoid}, t::term_t
)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t, PL_FUNCTOR_CHARS, codeunits("jmethodID"), 1, PL_POINTER,
        UInt(jm) % Int
    )
end

# PORT: jpl.c jni_unify_iref
# DIVERGES: (2). The blob's data are the bytes of the `jpl_pointer` (upstream: the `jref_handle` struct).
"Unify `t` with the `<jref>` blob of `iref`."
function jni_unify_iref(
    jpl::jpl_statics, ld::PL_local_data{T}, t::term_t, iref::jpl_pointer
)::Bool where {T}
    jref = collect(reinterpret(UInt8, [iref]))
    return PL_unify_blob(ld, t, jref, length(jref), jref_blob)
end

# PORT: jpl.c jni_jobject_to_term
# DIVERGES: (1), (2), (3).
"Unify `t` with the Java object `j`: `@(null)`, the atom of a String, or a `<jref>`."
function jni_jobject_to_term(
    jpl::jpl_statics, ld::PL_local_data{T}, j::jobject, t::term_t, env::Ptr{Cvoid}
)::Bool where {T}
    if j == C_NULL
        return PL_unify_term(
            _query_gd(ld), ld, t, PL_FUNCTOR_CHARS, codeunits("@"), 1, PL_CHARS,
            codeunits("null")
        )
    end
    isstr = ccall(
        jni_function(env, jni_env_slot.IsInstanceOf), jboolean,
        (Ptr{Cvoid}, jobject, jobject),
        env, j, jpl.str_class
    )
    if isstr != 0
        a = jni_String_to_atom(jpl, ld, env, j)     # its reference is given back: no PL_unregister_atom(a)
        return a !== nothing && PL_unify_atom(ld, t, a)
    end
    i = jni_object_to_iref(jpl, env, j)
    i === nothing || return jni_unify_iref(jpl, ld, t, i)
    @assert false
    return false
end

# PORT: jpl.c jni_object_to_iref
# DIVERGES: (2), (3). `jni_hr_add` answers its code and the iref.
"`obj`, a new JNI local reference, to its integerised canonical global equivalent; `nothing` where adding fails."
function jni_object_to_iref(
    jpl::jpl_statics, env::Ptr{Cvoid}, obj::jobject
)::Union{Nothing, jpl_pointer}
    r, iref = jni_hr_add(jpl, env, obj)
    if r == JNI_HR_ADD_NEW
        jpl.hr_add_count += 1                   # obj was novel, added to the table
        return iref
    elseif r == JNI_HR_ADD_OLD
        jpl.hr_old_count += 1                   # obj was already in the table
        return iref
    end
    return nothing                              # JNI_HR_ADD_FAIL, presumably
end

# PORT: jpl.c jni_tidy_iref_type_cache
# DIVERGES: (2). The goal is qualified `jpl:` where upstream passes the module to `PL_call`.
"Retract all `jpl_iref_type_cache(Iref, _)` facts."
function jni_tidy_iref_type_cache(
    jpl::jpl_statics, ld::PL_local_data{T}, iref::jpl_pointer
)::Bool where {T}
    if JPL_CACHE_TYPE_OF_REF
        goal = PL_new_term_ref(ld)
        return goal != 0 &&
               PL_unify_term(
                   _query_gd(ld), ld, goal, PL_FUNCTOR_CHARS, codeunits(":"), 2, PL_CHARS,
                   codeunits("jpl"),
                   PL_FUNCTOR_CHARS, codeunits("jpl_tidy_iref_type_cache"), 1, PL_INT, iref
               ) &&
               PL_call(_query_gd(ld), ld, goal, 0)
    end
    return true
end
