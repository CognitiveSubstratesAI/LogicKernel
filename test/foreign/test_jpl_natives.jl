# ORIGINAL: tests of packages/jpl/jpl_natives.jl (S13JPL9) through a `JNIEnv` of Julia functions; no swipl-devel
# counterpart (test_jpl.pl needs a JVM). Expected values of every group are read from jpl.c @ f225c2a78bc6: the
# getters and setters (c 3383-3583), the init natives (c 3223-3368), the Java names and signatures (their headers).
# NOT RUN when written (edit-only): test_jpl_natives has no verdict.
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "db", "index_testlib.jl"))
const _JPNK = LogicKernel
const _JPNT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# What the fake JNI functions read and write.
const _jpn_long = Ref(Int64(0))
const _jpn_sets = Vector{Tuple{Symbol, UInt, UInt, Any}}()
const _jpn_thrown = Vector{Tuple{UInt, String}}()
const _jpn_registered = Vector{Tuple{String, String}}()
const _jpn_class = Ref(UInt(0x50))

_jpn_get_long(e::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid})::Int64 = _jpn_long[]
_jpn_set(k::Symbol, o, f, v) = (push!(_jpn_sets, (k, UInt(o), UInt(f), v)); nothing)
_jpn_set_long(e::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid}, v::Int64)::Cvoid =
    _jpn_set(:long, o, f, v)
_jpn_set_int(e::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid}, v::Int32)::Cvoid =
    _jpn_set(:int, o, f, v)
_jpn_set_double(e::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid}, v::Float64)::Cvoid =
    _jpn_set(:double, o, f, v)
_jpn_set_object(e::Ptr{Cvoid}, o::Ptr{Cvoid}, f::Ptr{Cvoid}, v::Ptr{Cvoid})::Cvoid =
    _jpn_set(:object, o, f, UInt(v))
_jpn_global_ref(e::Ptr{Cvoid}, o::Ptr{Cvoid})::Ptr{Cvoid} = o + 0x1000
function _jpn_throw_new(e::Ptr{Cvoid}, c::Ptr{Cvoid}, msg::Cstring)::Int32
    push!(_jpn_thrown, (UInt(c), unsafe_string(msg)))
    return Int32(0)
end
_jpn_find_class(e::Ptr{Cvoid}, name::Cstring)::Ptr{Cvoid} =
    unsafe_string(name) == "org/jpl7/fli/Prolog" ? Ptr{Cvoid}(_jpn_class[]) : C_NULL
function _jpn_register(
    e::Ptr{Cvoid}, c::Ptr{Cvoid}, m::Ptr{_JPNK.JNINativeMethod}, n::Int32
)::Int32
    for i in 1:n
        r = unsafe_load(m, i)
        push!(_jpn_registered, (unsafe_string(r.name), unsafe_string(r.signature)))
    end
    return Int32(0)
end

# A `@cfunction` signature names no local variable.
const V = Ptr{Cvoid}
function _jpn_table()::Vector{Ptr{Cvoid}}
    s = _JPNK.jni_env_slot
    t = fill(C_NULL, 233)
    t[s.GetLongField + 1] = @cfunction(_jpn_get_long, Int64, (V, V, V))
    t[s.SetLongField + 1] = @cfunction(_jpn_set_long, Cvoid, (V, V, V, Int64))
    t[s.SetIntField + 1] = @cfunction(_jpn_set_int, Cvoid, (V, V, V, Int32))
    t[s.SetDoubleField + 1] = @cfunction(_jpn_set_double, Cvoid, (V, V, V, Float64))
    t[s.SetObjectField + 1] = @cfunction(_jpn_set_object, Cvoid, (V, V, V, V))
    t[s.NewGlobalRef + 1] = @cfunction(_jpn_global_ref, V, (V, V))
    t[s.ThrowNew + 1] = @cfunction(_jpn_throw_new, Int32, (V, V, Cstring))
    t[s.FindClass + 1] = @cfunction(_jpn_find_class, V, (V, Cstring))
    t[s.RegisterNatives + 1] = @cfunction(
        _jpn_register, Int32, (V, V, Ptr{_JPNK.JNINativeMethod}, Int32)
    )
    return t
end

# `f(env)` with a `JNIEnv *` over the fake table, the records emptied first.
function _jpn_with_env(f)
    foreach(empty!, (_jpn_sets, _jpn_thrown, _jpn_registered))
    table = _jpn_table()
    cell = [pointer(table)]
    GC.@preserve table cell f(Ptr{Cvoid}(pointer(cell)))
    return nothing
end

@testset "test_jpl_natives: holder getters and setters" begin
    jpl = _JPNK.jpl_statics()
    jpl.jLongHolderValue_f = Ptr{Cvoid}(UInt(0x11))
    jpl.jPointerHolderValue_f = Ptr{Cvoid}(UInt(0x12))
    jpl.jIntHolderValue_f = Ptr{Cvoid}(UInt(0x13))
    jpl.jDoubleHolderValue_f = Ptr{Cvoid}(UInt(0x14))
    jpl.jStringHolderValue_f = Ptr{Cvoid}(UInt(0x15))
    jpl.jObjectHolderValue_f = Ptr{Cvoid}(UInt(0x16))
    h, nul = Ptr{Cvoid}(UInt(0x99)), C_NULL
    _jpn_with_env() do env
        _jpn_long[] = -1
        for get in (
            _JPNK.getLongValue, _JPNK.getUIntPtrValue, _JPNK.getTermValue,
            _JPNK.getAtomValue,
            _JPNK.getFunctorValue, _JPNK.getQIDValue, _JPNK.getFIDValue,
            _JPNK.getPointerValue
        )
            @test get(jpl, env, h) == (true, -1)
            @test get(jpl, env, nul) == (false, 0)
        end
        @test _JPNK.setPointerValue(jpl, env, h, 5)
        @test _JPNK.setIntValue(jpl, env, h, 6)
        @test _JPNK.setLongValue(jpl, env, h, Int64(7))
        @test _JPNK.setUIntPtrValue(jpl, env, h, typemax(UInt))
        @test _JPNK.setDoubleValue(jpl, env, h, 2.5)
        @test _JPNK.setStringValue(jpl, env, h, Ptr{Cvoid}(UInt(0x42)))
        @test _JPNK.setObjectValue(jpl, env, h, Ptr{Cvoid}(UInt(0x43)))
        @test _jpn_sets == [
            (:long, 0x99, 0x12, 5), (:int, 0x99, 0x13, 6), (:long, 0x99, 0x11, 7),
            (:long, 0x99, 0x11, -1),
            (:double, 0x99, 0x14, 2.5), (:object, 0x99, 0x15, 0x42),
            (:object, 0x99, 0x16, 0x43)
        ]
        empty!(_jpn_sets)
        @test !_JPNK.setPointerValue(jpl, env, nul, 5)
        @test !_JPNK.setIntValue(jpl, env, nul, 6)
        @test !_JPNK.setLongValue(jpl, env, nul, Int64(7))
        @test !_JPNK.setUIntPtrValue(jpl, env, nul, 7)
        @test !_JPNK.setDoubleValue(jpl, env, nul, 2.5)
        @test !_JPNK.setStringValue(jpl, env, nul, h)
        @test !_JPNK.setObjectValue(jpl, env, nul, h)
        @test isempty(_jpn_sets)
    end
end

@testset "test_jpl_natives: init natives and registration" begin
    db = IxDB{_JPNT}()
    jpl = db.gd.jpl
    jpl.jJPLException_c = Ptr{Cvoid}(UInt(0x77))
    j, args = Ptr{Cvoid}(UInt(0x1)), Ptr{Cvoid}(UInt(0x200))
    _jpn_with_env() do env
        # status JPL_INIT_OK: the Prolog VM is initialised, so the default args are closed
        jpl.jpl_status = _JPNK.JPL_INIT_OK
        jpl.pvm_dia, jpl.pvm_aia = Ptr{Cvoid}(UInt(0x300)), Ptr{Cvoid}(UInt(0x400))
        @test _JPNK.Java_org_jpl7_fli_Prolog_get_1default_1init_1args(jpl, env, j) == C_NULL
        @test _JPNK.Java_org_jpl7_fli_Prolog_set_1default_1init_1args(jpl, env, j, args) ==
            0
        @test _JPNK.Java_org_jpl7_fli_Prolog_get_1actual_1init_1args(jpl, env, j) ==
            Ptr{Cvoid}(UInt(0x400))
        @test _JPNK.Java_org_jpl7_fli_Prolog_initialise(jpl, env, j) == 0
        @test jpl.pvm_dia == Ptr{Cvoid}(UInt(0x300)) && isempty(_jpn_thrown)

        @test _JPNK.Java_org_jpl7_fli_Prolog_set_1default_1init_1args(
            jpl, env, j, C_NULL
        ) == 0
        @test _jpn_thrown ==
            [(0x77, "org.jpl7.fli.Prolog.set_default_init_args() called with NULL arg")]

        # a failed initialisation: every native raises
        for status in (_JPNK.JPL_INIT_JPL_FAILED, _JPNK.JPL_INIT_PVM_FAILED)
            empty!(_jpn_thrown)
            jpl.jpl_status = status
            @test _JPNK.Java_org_jpl7_fli_Prolog_get_1default_1init_1args(jpl, env, j) ==
                C_NULL
            @test _JPNK.Java_org_jpl7_fli_Prolog_set_1default_1init_1args(
                jpl, env, j, args
            ) == 0
            @test _JPNK.Java_org_jpl7_fli_Prolog_get_1actual_1init_1args(jpl, env, j) ==
                C_NULL
            @test _JPNK.Java_org_jpl7_fli_Prolog_initialise(jpl, env, j) == 0
            @test last.(_jpn_thrown) == [
                "org.jpl7.fli.Prolog.$(n)(): initialisation has already failed" for n in (
                    "set_default_init_args", "set_default_init_args",
                    "get_actual_init_args", "initialise"
                )
            ]
        end

        # registration: the Java names and signatures of jpl.c, then the entries find this database
        empty!(_jpn_thrown)
        @test _JPNK.jpl_register_natives(jpl, db.ld, env)
        @test _jpn_registered[1:5] == [
            ("get_default_init_args", "()[Ljava/lang/String;"),
            ("set_default_init_args", "([Ljava/lang/String;)Z"),
            ("get_actual_init_args", "()[Ljava/lang/String;"),
            ("initialise", "()Z"),
            ("halt", "(I)V")
        ]
        # 5 of jpl_natives, 44 of jpl_fli, 4 of jpl_pool; Prolog.java declares no pool_engine_id
        @test length(_jpn_registered) == 53
        @test last.(_jpn_registered[50:53]) ==
            ["()I", "()Lorg/jpl7/fli/engine_t;", "()I", "()I"]
        @test first.(_jpn_registered[50:53]) ==
            ["thread_self", "attach_pool_engine", "release_pool_engine", "get_syntax"]
        @test !("pool_engine_id" in first.(_jpn_registered))
        # one native state for both entry files, and the natives' initialiser uses its engine
        @test _JPNK.jpl_native_state.ldmain === db.ld
        jpl.jpl_status = _JPNK.JPL_INIT_OK
        @test _JPNK.jpl_ensure_pvm_init(jpl, env)
        jpl.jpl_status = _JPNK.JPL_INIT_OK
        @test _JPNK._jpl_get_actual_init_args_entry(env, j) == Ptr{Cvoid}(UInt(0x400))
        jpl.jpl_status = _JPNK.JPL_INIT_PVM_FAILED
        @test _JPNK._jpl_initialise_entry(env, j) == 0
        @test length(_jpn_thrown) == 1
        # a throwing body becomes a JPLException and the zero value
        empty!(_jpn_thrown)
        @test _JPNK._jpl_native(_ -> error("boom"), env, Int32(0)) == 0
        @test _jpn_thrown == [(0x77, "boom")]

        _jpn_class[] = 0
        @test !_JPNK.jpl_register_natives(jpl, db.ld, env)
        _jpn_class[] = 0x50
    end
end
