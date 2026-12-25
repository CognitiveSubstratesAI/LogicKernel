# ORIGINAL: tests of packages/jpl/jpl_init.jl and jpl_func2.jl; no swipl-devel counterpart (test_jpl.pl needs a JVM).
# NOT RUN when written (edit-only): test_jpl_init and test_jpl_func2 have no verdict.
# Expected values: from jpl.c (2857-3210 for the initialisation, 2857 and after `default:` for the two predicates);
# swipl cannot answer for a C static or for a JNI call.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _JIK = LogicKernel

# A `JNIEnv` of C functions: each call is noted; `_ji_missing[]` is the class FindClass does not find.
const _ji_classes = String[]
const _ji_thrown = String[]
const _ji_stores = Int[]
const _ji_sigs = String[]
const _ji_missing = Ref("")
const _ji_length = Ref(Int32(0))

function _ji_find_class(env::Ptr{Cvoid}, name::Ptr{UInt8})::Ptr{Cvoid}
    s = unsafe_string(name)
    push!(_ji_classes, s)
    return s == _ji_missing[] ? C_NULL : Ptr{Cvoid}(0x100 + length(_ji_classes))
end
_ji_global(env::Ptr{Cvoid}, obj::Ptr{Cvoid})::Ptr{Cvoid} = obj
_ji_delete(env::Ptr{Cvoid}, obj::Ptr{Cvoid})::Cvoid = nothing
_ji_array(env::Ptr{Cvoid}, n::Int32, class::Ptr{Cvoid}, init::Ptr{Cvoid})::Ptr{Cvoid} =
    Ptr{Cvoid}(UInt(0x200 + n))
_ji_string(env::Ptr{Cvoid}, s::Ptr{UInt8})::Ptr{Cvoid} = Ptr{Cvoid}(UInt(0x300))
function _ji_store(env::Ptr{Cvoid}, a::Ptr{Cvoid}, i::Int32, v::Ptr{Cvoid})::Cvoid
    push!(_ji_stores, i)
    return nothing
end
function _ji_field(
    env::Ptr{Cvoid}, class::Ptr{Cvoid}, name::Ptr{UInt8}, sig::Ptr{UInt8}
)::Ptr{Cvoid}
    push!(_ji_sigs, unsafe_string(sig))
    return Ptr{Cvoid}(UInt(0x400))
end
function _ji_throw(env::Ptr{Cvoid}, class::Ptr{Cvoid}, msg::Ptr{UInt8})::Int32
    push!(_ji_thrown, unsafe_string(msg))
    return Int32(0)
end
_ji_array_length(env::Ptr{Cvoid}, a::Ptr{Cvoid})::Int32 = _ji_length[]

function _ji_table()
    t = fill(C_NULL, 232)
    s = _JIK.jni_env_slot
    P = Ptr{Cvoid}
    t[s.FindClass + 1] = @cfunction(_ji_find_class, Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{UInt8}))
    t[s.NewGlobalRef + 1] = @cfunction(_ji_global, Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid}))
    t[s.DeleteLocalRef + 1] = @cfunction(_ji_delete, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}))
    t[s.NewObjectArray + 1] = @cfunction(
        _ji_array, Ptr{Cvoid}, (Ptr{Cvoid}, Int32, Ptr{Cvoid}, Ptr{Cvoid})
    )
    t[s.NewStringUTF + 1] = @cfunction(_ji_string, Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{UInt8}))
    t[s.SetObjectArrayElement + 1] = @cfunction(
        _ji_store, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid}, Int32, Ptr{Cvoid})
    )
    t[s.GetFieldID + 1] = @cfunction(
        _ji_field, Ptr{Cvoid}, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Ptr{UInt8})
    )
    t[s.ThrowNew + 1] = @cfunction(_ji_throw, Int32, (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}))
    t[s.GetArrayLength + 1] = @cfunction(_ji_array_length, Int32, (Ptr{Cvoid}, Ptr{Cvoid}))
    return t
end

function _ji_reset(missing::String="")
    foreach(empty!, (_ji_classes, _ji_thrown, _ji_stores, _ji_sigs))
    _ji_missing[] = missing
    return _JIK.jpl_statics()
end

@testset "test_jpl_init" begin
    table = _ji_table()
    cell = [pointer(table)]
    GC.@preserve table cell begin
        env = Ptr{Cvoid}(pointer(cell))

        st = _ji_reset()
        @test _JIK.jpl_ensure_jpl_init(st, env)
        @test st.jpl_status == _JIK.JPL_INIT_PVM_MAYBE
        @test length(_ji_classes) == 18
        @test _ji_classes[1:3] ==
            ["java/lang/String", "org/jpl7/JPLException", "org/jpl7/fli/term_t"]
        @test _ji_classes[end] == "org/jpl7/fli/BooleanHolder"
        @test _ji_stores == [0, 1, 2, 3]
        @test _ji_sigs ==
            ["J", "J", "I", "J", "D", "Ljava/lang/String;", "Ljava/lang/Object;", "Z"]
        @test st.pvm_dia == Ptr{Cvoid}(UInt(0x204))
        @test st.jBooleanHolder_c != C_NULL
        @test _JIK.jpl_do_jpl_init(st, env)             # already attempted: skipped
        @test length(_ji_classes) == 18

        st = _ji_reset("org/jpl7/fli/atom_t")
        @test !_JIK.jpl_do_jpl_init(st, env)
        @test st.jpl_status == _JIK.JPL_INIT_JPL_FAILED
        @test _ji_thrown ==
            ["jpl_do_jpl_init(): failed to find org.jpl7.* or org.jpl7.fli.* classes"]
        @test _ji_classes[end] == "org/jpl7/fli/atom_t"

        st = _ji_reset("java/lang/String")
        @test !_JIK.jpl_do_jpl_init(st, env)
        @test _ji_thrown == [
            "jpl_do_jpl_init(): failed to find java.lang.String or create String[] pvm_dia"
        ]

        T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
        ld = _JIK.PL_local_data{T}(_JIK.PL_global_data{T}())
        for (status, message) in (
            (
                _JIK.JPL_INIT_RAW,
                "jpl_test_pvm_init(): called while jpl_status == JPL_INIT_RAW"
            ),
            (
                _JIK.JPL_INIT_JPL_FAILED,
                "jpl_test_pvm_init(): initialisation has already failed"
            ),
            (
                _JIK.JPL_INIT_PVM_FAILED,
                "jpl_test_pvm_init(): initialisation has already failed"
            ),
            (999, "jpl_test_pvm_init(): unknown jpl_status value")
        )
            st = _ji_reset()
            st.jpl_status = status
            @test !_JIK.jpl_test_pvm_init(st, ld, env)
            @test _ji_thrown == [message]
            @test st.jpl_status == _JIK.JPL_INIT_PVM_FAILED
        end

        st = _ji_reset()
        st.jpl_status = _JIK.JPL_INIT_PVM_MAYBE         # the global data is not initialised: no exception
        @test !_JIK.jpl_test_pvm_init(st, ld, env)
        @test isempty(_ji_thrown) && st.jpl_status == _JIK.JPL_INIT_PVM_MAYBE
        st.jpl_status = _JIK.JPL_INIT_OK
        @test _JIK.jpl_test_pvm_init(st, ld, env)
        @test _JIK.jpl_ensure_pvm_init(st, ld, env)

        @test !_JIK.jpl_do_pvm_init(st, ld, env)        # status is not PVM_MAYBE
        @test _ji_thrown ==
            ["jpl_do_pvm_init(): called while jpl_status != JPL_INIT_PVM_MAYBE"]
        for (dia, n, message) in (
            (C_NULL, 0, "jpl_do_pvm_init(): pvm_dia == NULL"),
            (
                Ptr{Cvoid}(UInt(0x200)),
                0,
                "jpl_do_pvm_init(): there are fewer than 1 default init args"
            )
        )
            st = _ji_reset()
            st.jpl_status = _JIK.JPL_INIT_PVM_MAYBE
            st.pvm_dia = dia
            _ji_length[] = Int32(n)
            @test !_JIK.jpl_do_pvm_init(st, ld, env)
            @test _ji_thrown == [message]
            @test st.jpl_status == _JIK.JPL_INIT_PVM_FAILED
        end
    end
end

# A `JavaVM` whose GetEnv answers an environment.
function _ji_get_env(vm::Ptr{Cvoid}, env::Ptr{Ptr{Cvoid}}, version::Cint)::Cint
    unsafe_store!(env, Ptr{Cvoid}(UInt(0x10)))
    return Cint(0)
end

@testset "test_jpl_func2" begin
    T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    ld = _JIK.PL_local_data{T}(_JIK.PL_global_data{T}())
    st = ld.GD.jpl
    table = fill(C_NULL, 8)
    table[_JIK.jni_invoke_slot.GetEnv + 1] = @cfunction(
        _ji_get_env, Cint, (Ptr{Cvoid}, Ptr{Ptr{Cvoid}}, Cint)
    )
    cell = [pointer(table)]
    GC.@preserve table cell begin
        st.jvm = Ptr{Cvoid}(pointer(cell))
        t0 = _JIK.PL_new_term_refs(ld, 6)
        ctx = _JIK.foreign_context{T}(0, UInt(0), nothing)
        @test _JIK.PL_put_integer(ld, t0, 1)            # no `case 1` in either switch
        @test _JIK.jni_func_3_plc(ld, t0, 5, ctx) == _JIK.FFALSE
        @test _JIK.jni_func_4_plc(ld, t0, 6, ctx) == _JIK.FFALSE
        st.jvm = C_NULL
    end
end
