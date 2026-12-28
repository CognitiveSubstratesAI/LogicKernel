# ORIGINAL: tests of packages/jpl `jni_void_3_plc`/`_4_plc` and `jni_func_0..2_plc` against a `JNIEnv` table of C
# functions; no swipl-devel counterpart. Expected calls are read off jpl.c 2101-2630: case N calls slot N of the table
# with the converted arguments in order. NOT RUN when written (edit-only): test_jpl_call has no verdict.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JPCK = LogicKernel
const _JPCT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _jpc_env = Ref(Ptr{Cvoid}(0))
const _jpc_log = Any[]
function _jpc_get_env(vm::Ptr{Cvoid}, env::Ptr{Ptr{Cvoid}}, version::Cint)::Cint
    unsafe_store!(env, _jpc_env[])
    return Cint(0)
end
_jpc_no_exception(env::Ptr{Cvoid})::Ptr{Cvoid} = C_NULL
function _jpc_array_length(env::Ptr{Cvoid}, a::Ptr{Cvoid})::Int32
    push!(_jpc_log, (171, a))
    return Int32(7)
end
function _jpc_int_region(
    env::Ptr{Cvoid}, a::Ptr{Cvoid}, s::Int32, l::Int32, buf::Ptr{Int32}
)::Cvoid
    push!(_jpc_log, (203, a, s, l, UInt(buf)))
    return nothing
end

# `argv` in consecutive term references, the last `nout` left unbound
function _jpc_args(ld, argv::Vector{String}, nout::Int)
    t0 = _JPCK.PL_new_term_refs(ld, length(argv) + nout)
    for (i, s) in enumerate(argv)
        @test _JPCK.PL_put_term_from_chars(
            ld, t0 + (i - 1), UInt32(_JPCK.REP_UTF8), -1, codeunits(s)
        )
    end
    return t0
end

"Put `jbuf(P, type)` into `t`, `P` the pointer integer of `p`: the reader takes no plain integer (jpl.c PL_get_pointer)."
function _jpc_jbuf!(ld, t, p::Int, type::Symbol)
    av = _JPCK.PL_new_term_refs(ld, 2)
    @test _JPCK.PL_put_pointer(ld, av, p)
    @test _JPCK.PL_put_atom(ld, av + 1, _JPCK.mk_sym(_JPCT, type))
    f = _JPCK.PL_new_functor(ld, _JPCK.mk_sym(_JPCT, :jbuf), 2)
    @test _JPCK.PL_cons_functor_v(ld, t, f, av)
    return nothing
end

@testset "test_jpl_call" begin
    gd = _JPCK.PL_global_data{_JPCT}()
    ld = _JPCK.PL_local_data{_JPCT}(gd)
    ctx = _JPCK.foreign_context{_JPCT}(0, 0, nothing)

    table = fill(C_NULL, 232)
    table[15 + 1] = @cfunction(_jpc_no_exception, Ptr{Cvoid}, (Ptr{Cvoid},))
    table[171 + 1] = @cfunction(_jpc_array_length, Int32, (Ptr{Cvoid}, Ptr{Cvoid}))
    table[203 + 1] = @cfunction(
        _jpc_int_region, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Int32, Int32, Ptr{Int32})
    )
    invoke_table = fill(C_NULL, 8)
    invoke_table[6 + 1] = @cfunction(
        _jpc_get_env, Cint, (Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, Cint)
    )
    env_cell = [pointer(table)]
    vm_cell = [pointer(invoke_table)]
    GC.@preserve table invoke_table env_cell vm_cell begin
        _jpc_env[] = Ptr{Cvoid}(pointer(env_cell))
        gd.jpl.jvm = Ptr{Cvoid}(pointer(vm_cell))

        # jni_func_1: GetArrayLength (case 171), the array may be @(null)
        empty!(_jpc_log)
        t = _jpc_args(ld, ["171", "@(null)"], 1)
        @test _JPCK.jni_func_1_plc(ld, t, 3, ctx) == _JPCK.FTRUE
        @test _jpc_log == Any[(171, C_NULL)]
        @test _JPCK.PL_get_integer(ld, t + 2) == 7

        # jni_void_4: GetIntArrayRegion (case 203)
        empty!(_jpc_log)
        t = _jpc_args(ld, ["203", "@(null)", "1", "2"], 1)
        _jpc_jbuf!(ld, t + 4, 4096, :int)
        @test _JPCK.jni_void_4_plc(ld, t, 5, ctx) == _JPCK.FTRUE
        @test _jpc_log == Any[(203, C_NULL, Int32(1), Int32(2), UInt(4096))]

        # a buffer of another type is refused, so nothing is called
        empty!(_jpc_log)
        t = _jpc_args(ld, ["203", "@(null)", "1", "2"], 1)
        _jpc_jbuf!(ld, t + 4, 4096, :long)
        @test _JPCK.jni_void_4_plc(ld, t, 5, ctx) == _JPCK.FFALSE
        @test isempty(_jpc_log)

        # numbers that are not in the switch, and jni_func_0, which has no case at all
        t = _jpc_args(ld, ["1", "@(null)", "0", "0"], 0)
        @test _JPCK.jni_void_3_plc(ld, t, 4, ctx) == _JPCK.FFALSE
        @test _JPCK.jni_void_4_plc(ld, t, 5, ctx) == _JPCK.FFALSE
        @test _JPCK.jni_func_2_plc(ld, t, 4, ctx) == _JPCK.FFALSE
        t = _jpc_args(ld, ["171"], 1)
        @test _JPCK.jni_func_0_plc(ld, t, 2, ctx) == _JPCK.FFALSE
        @test isempty(_jpc_log)
    end
end
