# ORIGINAL: white-box tests of packages/jpl (jpl_buffers.jl, jpl_jvm.jl), the parts that need no Java VM; no swipl-devel
# counterpart (test_jpl.pl needs a JVM). Expected values: from jpl.c @ f225c2a78bc6 and jpl.pl `check_lib/1`, per group;
# swipl gives none here (its predicates are internal to library(jpl) and this machine's swipl has no JPL run).
# NOT RUN when written (edit-only): test_jpl_jvm has no verdict.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# A `JNIEnv` of one function: `ExceptionOccurred` answers that there is none.
_jpl_no_exception(env::Ptr{Cvoid})::Ptr{Cvoid} = C_NULL

"An engine, `n` fresh term references and a control."
function _jpl_engine(n::Int)
    db = _RDB(LK.PL_global_data{_R}())
    LK.PL_open_foreign_frame(db.ld)
    t = LK.PL_new_term_refs(db.ld, n)
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    return db.ld, t, ctx
end

@testset "test_jpl_jvm: the libjvm lookup (jpl.c's build and jpl.pl java_home/1)" begin
    mktempdir() do home
        c = LK.jpl_libjvm_candidates(home)
        @test startswith(c[1], home) && occursin("server", c[1])
        @test startswith(c[2], joinpath(home, "jre"))
        @test !any(
            f -> startswith(f, home), LK.jpl_libjvm_candidates(joinpath(home, "absent"))
        )
        @test LK.jpl_libjvm_candidates(nothing)[1] ==
            LK.jpl_libjvm_candidates(joinpath(home, "absent"))[1]
        @test LK.jpl_load_libjvm([joinpath(home, "libjvm.so")]) == C_NULL
        @test LK.jpl_load_libjvm(String[]) == C_NULL
    end
end

@testset "test_jpl_jvm: a missing libjvm raises (jpl.pl check_lib/1)" begin
    ld, _, _ = _jpl_engine(1)
    @test ld.exception_term == 0
    @test !LK.jpl_no_libjvm(ld)
    @test ld.exception_term != 0
end

@testset "test_jpl_jvm: fix_thread_stack, jni_create_jvm (jpl.c)" begin
    @test LK.fix_thread_stack(["-Xrs"]) == ["-Xrs", "-Xss1280k"]
    @test LK.fix_thread_stack(["-Xss2m", "-Xrs"]) == ["-Xss2m", "-Xrs"]
    st = LK.jpl_statics()
    st.jvm = Ptr{Cvoid}(UInt(0x10))                                       # already initialised: nothing is called
    @test LK.jni_create_jvm(st, nothing) == 1
end

@testset "test_jpl_jvm: jni_check_exception with none pending (jpl.c)" begin
    ld, _, _ = _jpl_engine(1)
    table = fill(C_NULL, 16)
    table[16] = @cfunction(_jpl_no_exception, Ptr{Cvoid}, (Ptr{Cvoid},))      # slot 15
    cell = [pointer(table)]
    GC.@preserve table cell begin
        @test LK.jni_check_exception(LK.jpl_statics(), ld, Ptr{Cvoid}(pointer(cell)))
    end
end

@testset "test_jpl_jvm: buffers (jpl.c jni_alloc_buffer_plc and the others)" begin
    ld, t, ctx = _jpl_engine(3)
    xc, len, buf = t, t + 1, t + 2

    # a transput code without a size, and a negative length, fail
    LK.PL_put_integer(ld, xc, LK.JNI_XPUT_REF)
    LK.PL_put_integer(ld, len, 1)
    @test LK.jni_alloc_buffer_plc(ld, xc, 3, ctx) == LK.FFALSE
    LK.PL_put_integer(ld, xc, LK.JNI_XPUT_BYTE)
    LK.PL_put_integer(ld, len, -1)
    @test LK.jni_alloc_buffer_plc(ld, xc, 3, ctx) == LK.FFALSE

    LK.PL_put_integer(ld, len, 3)
    @test LK.jni_alloc_buffer_plc(ld, xc, 3, ctx) == LK.FTRUE
    p = LK.PL_get_pointer(ld, buf)
    bytes = Ptr{Int8}(p % UInt)
    for (i, v) in enumerate(Int8[-128, 5, 127])
        unsafe_store!(bytes, v, i)
    end

    # jni_fetch_buffer_value(+Pointer, +Index, -Value, +Xput): signed bytes, index from 0
    fa = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_pointer(ld, fa, p)
    LK.PL_put_integer(ld, fa + 1, 2)
    LK.PL_put_integer(ld, fa + 3, LK.JNI_XPUT_BYTE)
    @test LK.jni_fetch_buffer_value_plc(ld, fa, 4, ctx) == LK.FTRUE
    @test LK.PL_get_integer(ld, fa + 2) == 127
    LK.PL_put_integer(ld, fa + 3, LK.JNI_XPUT_REF)                  # primitive types only
    @test LK.jni_fetch_buffer_value_plc(ld, fa, 4, ctx) == LK.FFALSE

    # jni_byte_buf_length_to_codes(+jbuf(P, byte), +Length, -Codes)
    ca = LK.PL_new_term_refs(ld, 3)
    args = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_pointer(ld, args, p)
    LK.PL_put_atom(ld, args + 1, LK.mk_sym(_R, :byte))
    jbuf = LK.PL_new_functor(ld, LK.mk_sym(_R, :jbuf), 2)
    LK.PL_cons_functor_v(ld, ca, jbuf, args)
    LK.PL_put_integer(ld, ca + 1, 3)
    @test LK.jni_byte_buf_length_to_codes_plc(ld, ca, 3, ctx) == LK.FTRUE
    l = LK.PL_copy_term_ref(ld, ca + 2)
    h = LK.PL_new_term_ref(ld)
    got = Int[]
    while LK.PL_get_list(ld, l, h, l)
        push!(got, LK.PL_get_integer(ld, h))
    end
    @test got == [-128, 5, 127]

    fr = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_pointer(ld, fr, p)
    @test LK.jni_free_buffer_plc(ld, fr, 1, ctx) == LK.FTRUE
end
