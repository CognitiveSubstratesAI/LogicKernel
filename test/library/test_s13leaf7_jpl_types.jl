# ORIGINAL: S13LEAF7 — white-box test of packages/jpl/jpl_types.jl. No terms: term-free. No Java is started.

using Test, LogicKernel
const LK = LogicKernel

@testset "jpl records" begin
    @test sizeof.((
        LK.jboolean, LK.jbyte, LK.jchar, LK.jshort, LK.jint, LK.jlong, LK.jfloat, LK.jdouble
    )) ==
        (1, 1, 2, 2, 4, 8, 4, 8)                                       # <jni.h>
    @test LK.jsize === LK.jint && sizeof(LK.jvalue) == 8
    @test LK.JPL_INIT_RAW == 101 && LK.JPL_SYNTAX_UNDEFINED == 201       # jpl.c
    st = LK.jpl_statics()
    @test st.jvm == C_NULL
    @test st.jvm_dia == ["-Xrs"]
    @test st.jvm_aia === nothing && st.hr_table === nothing
    @test (st.hr_add_count, st.hr_old_count, st.hr_del_count, st.engines_allocated) ==
        (0, 0, 0, 0)
    @test st.jpl_status == LK.JPL_INIT_RAW && st.jpl_syntax == LK.JPL_SYNTAX_UNDEFINED
    @test isempty(st.engines)
    @test st.pvm_dia == C_NULL && st.pvm_aia == C_NULL
    @test all(
        i -> getfield(st, i) == C_NULL,
        findfirst(==(:c_class), collect(fieldnames(LK.jpl_statics))):fieldcount(
            LK.jpl_statics
        )
    )
    push!(st.jvm_dia, "-Xmx1g")
    @test LK.jpl_statics().jvm_dia == ["-Xrs"]                           # one record per database
end
