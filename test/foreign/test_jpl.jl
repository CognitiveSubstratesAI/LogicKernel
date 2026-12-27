# ORIGINAL: tests of packages/jpl (piece 1); no swipl-devel counterpart (test_jpl.pl needs a JVM and comes last).
# NOT RUN when written (edit-only): test_jpl has no verdict.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JPLK = LogicKernel

# A `JavaVM` of two C functions: GetEnv answers `_jpl_rc[]`, AttachCurrentThread attaches.
const _jpl_rc = Ref(Cint(0))
function _jpl_get_env(vm::Ptr{Cvoid}, env::Ptr{Ptr{Cvoid}}, version::Cint)::Cint
    unsafe_store!(env, Ptr{Cvoid}(UInt(version == 0x00010002 ? 0x10 : 0x0)))
    return _jpl_rc[]
end
function _jpl_attach(vm::Ptr{Cvoid}, env::Ptr{Ptr{Cvoid}}, args::Ptr{Cvoid})::Cint
    unsafe_store!(env, Ptr{Cvoid}(UInt(0x20)))
    return Cint(0)
end

@testset "test_jpl: piece 1" begin
    # the slots of the JNI specification's function tables
    s = _JPLK.jni_env_slot
    @test (s.FindClass, s.NewGlobalRef, s.NewString, s.NewObjectArray, s.RegisterNatives) ==
        (6, 21, 163, 172, 215)
    @test (_JPLK.jni_invoke_slot.AttachCurrentThread, _JPLK.jni_invoke_slot.GetEnv) ==
        (4, 6)

    out = UInt16[]
    _JPLK.utf16_put_jchar(out, Int(0xffff))
    _JPLK.utf16_put_jchar(out, Int(0x1f600))
    @test out == UInt16[0xffff, 0xd83d, 0xde00]

    @test _JPLK.jpl_c_lib_version() == "7.6.1-stable"
    @test _JPLK.jni_size[_JPLK.JNI_XPUT_LONG + 1] == 8
    @test _JPLK.jni_size[_JPLK.JNI_XPUT_CHAR + 1] == 2
    @test _JPLK.jni_size[_JPLK.JNI_XPUT_REF + 1] == 0

    st = _JPLK.jpl_statics()
    @test (st.jpl_status, st.jpl_syntax, st.jvm, st.hr_table) == (101, 201, C_NULL, nothing)
    @test st.jvm_dia == ["-Xrs"]

    table = fill(C_NULL, 8)
    table[5] = @cfunction(_jpl_attach, Cint, (Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, Ptr{Cvoid}))
    table[7] = @cfunction(_jpl_get_env, Cint, (Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, Cint))
    cell = [pointer(table)]
    GC.@preserve table cell begin
        st.jvm = Ptr{Cvoid}(pointer(cell))
        _jpl_rc[] = 0                               # JNI_OK
        @test _JPLK.jni_env(st) == Ptr{Cvoid}(UInt(0x10))
        _jpl_rc[] = -2                              # JNI_EDETACHED
        @test _JPLK.jni_env(st) == Ptr{Cvoid}(UInt(0x20))
        _jpl_rc[] = -3                              # JNI_EVERSION
        @test _JPLK.jni_env(st) == C_NULL
    end
end
