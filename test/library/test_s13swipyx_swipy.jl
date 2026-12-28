# ORIGINAL: S13SWIPYX — `swipl_initialize` of mod_swipl.c. NOT RUN when written (edit-only). Needs
# libpython3.12.so.1.0. The C builds it only into the pip package, so swipl itself cannot be asked for these values;
# the expected texts and results are read from the C.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("py_host.jl")
const _SX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a tuple of Python `str`
function _sx_argv(py, words::Vector{String})
    args = ccall(py.base.PyTuple_New, LK.PyObjectPtr, (Cssize_t,), length(words))
    for (i, w) in enumerate(words)
        obj = ccall(py.base.base.PyUnicode_FromString, LK.PyObjectPtr, (Cstring,), w)
        ccall(
            py.base.PyTuple_SetItem,
            Cint,
            (LK.PyObjectPtr, Cssize_t, LK.PyObjectPtr),
            args,
            i - 1,
            obj
        )
    end
    return args
end

@testset "swipl_initialize loads library(janus) and imports it [$(nameof(_SX))]" begin
    gd = LK.PL_global_data{_SX}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_SX}(gd)
    py_host(ld) do py
        LK.janus_statics.py_initialize_done = false     # so the call below is what sets it
        args = _sx_argv(py, ["swipl", "-f", "none", "-F", "none", "-q"])
        out = LK.swipl_initialize(py, ld, LK.PyObjectPtr(C_NULL), args)
        # `janus_swi.janus` exists only in the pip package: that import fails here, and the C goes on to answer True
        ccall(py.base.base.PyErr_Clear, Cvoid, ())
        @test out == py.base._Py_TrueStruct
        @test gd.initialised
        @test LK.janus_statics.py_initialize_done
        @test LK.swipl_module_state.ldmain === ld
    end
end

@testset "swipl_initialize: an argument that is no str fails the assert" begin
    gd = LK.PL_global_data{_SX}()
    ld = LK.PL_local_data{_SX}(gd)
    py_host(ld) do py
        args = ccall(py.base.PyTuple_New, LK.PyObjectPtr, (Cssize_t,), 1)
        n = ccall(py.base.PyLong_FromLongLong, LK.PyObjectPtr, (Clonglong,), 1)
        ccall(
            py.base.PyTuple_SetItem,
            Cint,
            (LK.PyObjectPtr, Cssize_t, LK.PyObjectPtr),
            args,
            0,
            n
        )
        @test_throws AssertionError LK.swipl_initialize(
            py, ld, LK.PyObjectPtr(C_NULL), args
        )
        @test !gd.initialised
    end
end

@testset "the method table is that of the build without PYTHON_PACKAGE" begin
    LK._swipl_build_module_def()
    names = [
        unsafe_string(m.ml_name) for m in LK.swiplMethods if m.ml_name !== Cstring(C_NULL)
    ]
    @test length(names) == 10
    @test !("initialize" in names)
end

# term-free: the table maps a text to a `PyObject *`
@testset "hash.c's table: what a caller sees of py_add_hashmap and py_lookup_hashmap" begin
    t = Dict{String, LK.PyObjectPtr}()
    a, b = LK.PyObjectPtr(UInt(16)), LK.PyObjectPtr(UInt(32))
    @test LK.py_lookup_hashmap(t, "m") == C_NULL
    @test LK.py_add_hashmap(t, "m", a) == C_NULL        # new name: nothing replaced
    @test LK.py_lookup_hashmap(t, "m") == a
    @test LK.py_add_hashmap(t, "m", a) == C_NULL        # the same object: `old` is not written
    @test LK.py_add_hashmap(t, "m", b) == a             # another object: the replaced one
    @test LK.py_lookup_hashmap(t, "m") == b
    @test LK.py_lookup_hashmap(t, "n") == C_NULL
    @test length(t) == 1
end

# term-free: a libpython table whose `Py_DecRef` records its argument
const _SX_DROPPED = LK.PyObjectPtr[]
_sx_decref(o::LK.PyObjectPtr)::Cvoid = (push!(_SX_DROPPED, o); nothing)

@testset "delayed_decref drops the queued references, the last one queued first" begin
    f = @cfunction(_sx_decref, Cvoid, (LK.PyObjectPtr,))
    py = LK.py_api_t((n === :Py_DecRef ? f : C_NULL for n in fieldnames(LK.py_api_t))...)
    saved = LK.janus_statics.delayed
    queued = [LK.PyObjectPtr(UInt(16k)) for k in 1:3]
    LK.janus_statics.delayed = copy(queued)
    empty!(_SX_DROPPED)
    @test LK.delayed_decref(py) == 0
    @test _SX_DROPPED == reverse(queued)
    @test isempty(LK.janus_statics.delayed)
    LK.janus_statics.delayed = saved
end

# 10.1.21 (packages-swipy d10b6b5): the release hook queues the reference, whoever holds the GIL.
@testset "release_python_object queues the reference, delay_decref [$(nameof(_SX))]" begin
    ld = LK.PL_local_data{_SX}(LK.PL_global_data{_SX}())
    LK.PL_open_foreign_frame(ld)
    st = LK.janus_statics
    api, saved = st.api, st.delayed
    st.api = nothing                                    # the blob is made without Py_IncRef
    st.delayed = LK.PyObjectPtr[LK.PyObjectPtr(UInt(0x10))]
    try
        t = LK.PL_new_term_ref(ld)
        @test LK.unify_py_obj(ld, t, LK.PyObjectPtr(UInt(0x20)))
        w = LK._atom_word!(ld, LK.PL_get_atom(ld, t))
        @test LK.release_python_object(ld, w)
        @test st.delayed ==
            LK.PyObjectPtr[LK.PyObjectPtr(UInt(0x10)), LK.PyObjectPtr(UInt(0x20))]
    finally
        st.api, st.delayed = api, saved
    end
    @test LK.PY_OBJECT.flags == LK.PL_BLOB_UNIQUE | LK.PL_BLOB_NOCOPY | LK.PL_BLOB_LOCAL
end

# 10.1.21 (packages-swipy 459af9c). term-free: a libpython table at its recursion limit, without an error value
const _SX_LEFT = Ref(0)
_sx_enter(where::Ptr{UInt8})::Cint = Cint(-1)
_sx_leave()::Cvoid = (_SX_LEFT[] += 1; nothing)
_sx_fetch(a::Ptr{Ptr{Cvoid}}, b::Ptr{Ptr{Cvoid}}, c::Ptr{Ptr{Cvoid}})::Cvoid = nothing

@testset "py_unify and py_from_prolog at Python's recursion limit [$(nameof(_SX))]" begin
    stubs = Dict{Symbol, Ptr{Cvoid}}(
        :Py_EnterRecursiveCall => @cfunction(_sx_enter, Cint, (Ptr{UInt8},)),
        :Py_LeaveRecursiveCall => @cfunction(_sx_leave, Cvoid, ()),
        :PyErr_Fetch => @cfunction(
            _sx_fetch, Cvoid, (Ptr{Ptr{Cvoid}}, Ptr{Ptr{Cvoid}}, Ptr{Ptr{Cvoid}})
        )
    )
    py = LK.py_api_t((get(stubs, n, C_NULL) for n in fieldnames(LK.py_api_t))...)
    for direction in (:to_prolog, :to_python)
        ld = LK.PL_local_data{_SX}(LK.PL_global_data{_SX}())
        LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_ref(ld)
        ok = if direction === :to_prolog
            LK.py_unify(py, ld, t, LK.PyObjectPtr(UInt(0x10)), UInt16(0))
        else
            LK.py_from_prolog(py, ld, t, Ref{LK.PyObjectPtr}(C_NULL))
        end
        @test !ok
        ex = LK.PL_exception(ld, 0)                     # error(python_error('RecursionError', none), _)
        @test ex != 0
        a = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_is_functor(ld, ex, lk_sym(_SX, :error), 2)
        @test LK.PL_get_arg(ld, 2, ex, a) && LK.PL_is_variable(ld, a)
        @test LK.PL_get_arg(ld, 1, ex, a) &&
            LK.PL_is_functor(ld, a, lk_sym(_SX, :python_error), 2)
        @test LK.PL_get_arg(ld, 1, a, a + 1) &&
            lk_eq(LK.PL_get_atom(ld, a + 1), lk_sym(_SX, :RecursionError))
        @test LK.PL_get_arg(ld, 2, a, a + 1) &&
            lk_eq(LK.PL_get_atom(ld, a + 1), lk_sym(_SX, :none))
        @test _SX_LEFT[] == 0                           # not entered, so not left
    end
end
