# ORIGINAL: white-box tests of packages/jpl/jpl_convert.jl (piece 2), the parts that call no JNI function; no
# swipl-devel counterpart (test_jpl.pl needs a JVM and comes last). swipl answers none of these C functions: every
# expectation below is read off jpl.c @ f225c2a78bc6, lines 548-1033.
# NOT RUN when written (edit-only): test_jpl_convert has no verdict.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JPCK = LogicKernel
const _JPCT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A new engine and the statics of a process without a JVM."
function _jpc_new()
    ld = _JPCK.PL_local_data{_JPCT}(_JPCK.PL_global_data{_JPCT}())
    return (ld, _JPCK.jpl_statics())
end

"A new term reference holding the term `text` reads as."
function _jpc_term(ld, text::String)
    t = _JPCK.PL_new_term_ref(ld)
    _JPCK.PL_put_term_from_chars(ld, t, UInt32(_JPCK.REP_UTF8), -1, codeunits(text)) ||
        error("no term: $text")
    return t
end

"A new term reference holding `name(P)` or `name(P, type)`, `P` the pointer integer of `p` (jpl.c PL_POINTER)."
function _jpc_handle(ld, name::Symbol, p::Int, type::Union{Nothing, Symbol}=nothing)
    n = type === nothing ? 1 : 2
    av = _JPCK.PL_new_term_refs(ld, n)
    t = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.PL_put_pointer(ld, av, p)
    type === nothing || _JPCK.PL_put_atom(ld, av + 1, _JPCK.mk_sym(_JPCT, type))
    f = _JPCK.PL_new_functor(ld, _JPCK.mk_sym(_JPCT, name), n)
    @test _JPCK.PL_cons_functor_v(ld, t, f, av)
    return t
end

@testset "test_jpl_convert: booleans and the integer ranges" begin
    ld, j = _jpc_new()
    t(s) = _jpc_term(ld, s)
    @test _JPCK.jni_term_to_jboolean(j, ld, t("@(true)")) === UInt8(1)
    @test _JPCK.jni_term_to_jboolean(j, ld, t("@(false)")) === UInt8(0)
    @test _JPCK.jni_term_to_jboolean(j, ld, t("@(null)")) === nothing
    @test _JPCK.jni_term_to_jboolean(j, ld, t("true")) === nothing

    @test _JPCK.jni_term_to_jchar(j, ld, t("0")) === UInt16(0)
    @test _JPCK.jni_term_to_jchar(j, ld, t("65535")) === UInt16(65535)
    @test _JPCK.jni_term_to_jchar(j, ld, t("-1")) === nothing
    @test _JPCK.jni_term_to_jchar(j, ld, t("65536")) === nothing
    @test _JPCK.jni_term_to_jbyte(j, ld, t("-128")) === Int8(-128)
    @test _JPCK.jni_term_to_jbyte(j, ld, t("127")) === Int8(127)
    @test _JPCK.jni_term_to_jbyte(j, ld, t("-129")) === nothing
    @test _JPCK.jni_term_to_jbyte(j, ld, t("128")) === nothing
    @test _JPCK.jni_term_to_jshort(j, ld, t("-32768")) === Int16(-32768)
    @test _JPCK.jni_term_to_jshort(j, ld, t("32767")) === Int16(32767)
    @test _JPCK.jni_term_to_jshort(j, ld, t("-32769")) === nothing
    @test _JPCK.jni_term_to_jshort(j, ld, t("32768")) === nothing

    @test _JPCK.jni_term_to_jint(j, ld, t("-2147483648")) === typemin(Int32)
    @test _JPCK.jni_term_to_jint(j, ld, t("2147483648")) === nothing
    @test _JPCK.jni_term_to_jsize(j, ld, t("7")) === Int32(7)
    @test _JPCK.jni_term_to_non_neg_jsize(j, ld, t("0")) === Int32(0)
    @test _JPCK.jni_term_to_non_neg_jsize(j, ld, t("-1")) === nothing
    @test _JPCK.jni_term_to_non_neg_jsize(j, ld, t("4294967299")) === Int32(3)     # (jsize)i
    @test _JPCK.jni_term_to_jlong(j, ld, t("9223372036854775807")) === typemax(Int64)
    @test _JPCK.jni_term_to_jlong(j, ld, t("a")) === nothing
end

@testset "test_jpl_convert: floats, ids, buffers" begin
    ld, j = _jpc_new()
    t(s) = _jpc_term(ld, s)
    @test _JPCK.jni_term_to_jfloat(j, ld, t("1.5")) === 1.5f0
    @test _JPCK.jni_term_to_jfloat(j, ld, t("3")) === 3.0f0
    @test _JPCK.jni_term_to_jfloat(j, ld, t("a")) === nothing
    @test _JPCK.jni_term_to_jdouble(j, ld, t("0.1")) === 0.1
    @test _JPCK.jni_term_to_jdouble(j, ld, t("-2")) === -2.0

    # the pointer arguments are pointer integers: PL_get_pointer takes no plain integer (0bf03c7fb)
    h(name, p, type=nothing) = _jpc_handle(ld, name, p, type)
    @test _JPCK.jni_term_to_jfieldID(j, ld, h(:jfieldID, 4096)) === Ptr{Cvoid}(UInt(4096))
    @test _JPCK.jni_term_to_jfieldID(j, ld, h(:jmethodID, 4096)) === nothing
    @test _JPCK.jni_term_to_jfieldID(j, ld, t("jfieldID(4096)")) === nothing
    @test _JPCK.jni_term_to_jmethodID(j, ld, h(:jmethodID, 4096)) ===
        Ptr{Cvoid}(UInt(4096))
    @test _JPCK.jni_term_to_jmethodID(j, ld, t("jmethodID(4096)")) === nothing
    # what jni_jfieldID_to_term and jni_jmethodID_to_term make is read back
    r = _JPCK.PL_new_term_refs(ld, 2)
    @test _JPCK.jni_jfieldID_to_term(j, ld, Ptr{Cvoid}(UInt(4096)), r)
    @test _JPCK.jni_term_to_jfieldID(j, ld, r) === Ptr{Cvoid}(UInt(4096))
    @test _JPCK.jni_jmethodID_to_term(j, ld, Ptr{Cvoid}(UInt(4096)), r + 1)
    @test _JPCK.jni_term_to_jmethodID(j, ld, r + 1) === Ptr{Cvoid}(UInt(4096))
    @test _JPCK.jni_term_to_jmethodID(j, ld, t("jmethodID(a)")) === nothing

    @test _JPCK.jni_term_to_jint_buf(j, ld, h(:jbuf, 4096, :int)) ===
        Ptr{Int32}(UInt(4096))
    @test _JPCK.jni_term_to_jint_buf(j, ld, t("jbuf(4096, int)")) === nothing
    @test _JPCK.jni_term_to_jbyte_buf(j, ld, h(:jbuf, 4096, :int)) === nothing
    @test _JPCK.jni_term_to_jdouble_buf(j, ld, h(:jbuf, 8, :double)) ===
        Ptr{Float64}(UInt(8))
    @test _JPCK.jni_term_to_jboolean_buf(j, ld, t("jbuf(a, boolean)")) === nothing
    @test _JPCK.jni_term_to_charP(j, ld, t("abc")) == Vector{UInt8}("abc")
    @test _JPCK.jni_term_to_charP(j, ld, t("1")) === nothing
    @test _JPCK.PL_put_pointer(ld, r, 16)
    @test _JPCK.jni_term_to_pointer(j, ld, r) === Ptr{UInt64}(UInt(16))
    @test _JPCK.jni_term_to_pointer(j, ld, t("16")) === nothing
end

@testset "test_jpl_convert: references without a JVM" begin
    ld, j = _jpc_new()
    t(s) = _jpc_term(ld, s)
    env = Ptr{Cvoid}(C_NULL)                                # no path below calls a JNI function
    null = t("@(null)")
    @test _JPCK.jni_term_to_ref(j, ld, null, env) === C_NULL
    @test _JPCK.jni_term_to_jarray(j, ld, null, env) === C_NULL
    @test _JPCK.jni_term_to_int_jarray(j, ld, null, env) === C_NULL
    @test _JPCK.jni_term_to_jobject(j, ld, null, env) === nothing
    @test _JPCK.jni_term_to_jclass(j, ld, null, env) === nothing
    @test _JPCK.jni_term_to_ref(j, ld, t("@(true)"), env) === nothing
    @test _JPCK.jni_term_to_ref(j, ld, t("1"), env) === nothing

    # the <jref> blob (piece 3's jref_blob) and back
    r = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.jni_unify_iref(j, ld, r, Int(0x1234560))
    @test _JPCK.jni_term_to_ref(j, ld, r, env) === Ptr{Cvoid}(UInt(0x1234560))
    @test _JPCK.jni_term_to_jobject(j, ld, r, env) === Ptr{Cvoid}(UInt(0x1234560))

    n = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.jni_jobject_to_term(j, ld, C_NULL, n, env)
    @test _JPCK.jni_term_to_ref(j, ld, n, env) === C_NULL
    @test !_JPCK.jni_jobject_to_term(j, ld, C_NULL, t("@(true)"), env)
end

@testset "test_jpl_convert: Java values to terms" begin
    ld, j = _jpc_new()
    t(s) = _jpc_term(ld, s)
    v = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.jni_jboolean_to_term(j, ld, UInt8(1), v)
    @test _JPCK.jni_term_to_jboolean(j, ld, v) === UInt8(1)
    @test !_JPCK.jni_jboolean_to_term(j, ld, UInt8(0), v)
    @test _JPCK.jni_jboolean_to_term(j, ld, UInt8(0), t("@(false)"))

    @test _JPCK.jni_jchar_to_term(j, ld, UInt16(65535), t("65535"))
    @test _JPCK.jni_jbyte_to_term(j, ld, Int8(-1), t("-1"))
    @test _JPCK.jni_jshort_to_term(j, ld, Int16(-2), t("-2"))
    @test _JPCK.jni_jint_to_term(j, ld, typemin(Int32), t("-2147483648"))
    @test _JPCK.jni_jlong_to_term(j, ld, typemax(Int64), t("9223372036854775807"))
    @test !_JPCK.jni_jint_to_term(j, ld, Int32(1), t("2"))
    @test _JPCK.jni_jfloat_to_term(j, ld, 1.5f0, t("1.5"))
    @test _JPCK.jni_jdouble_to_term(j, ld, 0.1, t("0.1"))
    @test !_JPCK.jni_jdouble_to_term(j, ld, 1.0, t("1"))                          # 1.0 does not unify with 1

    f = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.jni_jfieldID_to_term(j, ld, Ptr{Cvoid}(UInt(4096)), f)
    @test _JPCK.jni_term_to_jfieldID(j, ld, f) === Ptr{Cvoid}(UInt(4096))
    m = _JPCK.PL_new_term_ref(ld)
    @test _JPCK.jni_jmethodID_to_term(j, ld, Ptr{Cvoid}(UInt(8)), m)
    @test _JPCK.jni_term_to_jmethodID(j, ld, m) === Ptr{Cvoid}(UInt(8))
    @test _JPCK.jni_tidy_iref_type_cache(j, ld, 1)                                # JPL_CACHE_TYPE_OF_REF FALSE
end
