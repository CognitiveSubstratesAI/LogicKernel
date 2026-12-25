# ORIGINAL: S13SWIPYX — `swipl_initialize` of mod_swipl.c. NOT RUN when written (edit-only). Needs
# libpython3.12.so.1.0. The C builds it only into the pip package, so swipl itself cannot be asked for these values;
# the expected texts and results are read from the C.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SX = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _sx_add_python_path()
    dir = abspath(joinpath(@__DIR__, "..", "..", "packages", "swipy", "python"))
    for name in LK.PY_LIBRARIES
        handle = LK.PL_dlopen(name, LK.RTLD_NOW | LK.RTLD_GLOBAL)
        handle == C_NULL && continue
        run = LK.PL_dlsym(handle, "PyRun_SimpleString")
        code = "import sys\nsys.path.insert(0, $(repr(dir)))\n"
        return ccall(run, Cint, (Cstring,), code) == 0
    end
    return false
end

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
    state = LK.py_gil_ensure(ld)
    @test state !== nothing
    @test _sx_add_python_path()
    py = LK.mod_swipl_module_load_api()
    @test py !== nothing
    args = _sx_argv(py, ["swipl", "-f", "none", "-F", "none", "-q"])
    out = LK.swipl_initialize(py, ld, LK.PyObjectPtr(C_NULL), args)
    @test out == py.base._Py_TrueStruct
    @test gd.initialised
    @test LK.janus_statics.py_initialize_done
    @test LK.swipl_module_state.ldmain === ld
    LK.py_gil_release(state)
end

@testset "swipl_initialize: an argument that is no str fails the assert" begin
    gd = LK.PL_global_data{_SX}()
    ld = LK.PL_local_data{_SX}(gd)
    state = LK.py_gil_ensure(ld)
    py = LK.mod_swipl_module_load_api()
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
    @test_throws AssertionError LK.swipl_initialize(py, ld, LK.PyObjectPtr(C_NULL), args)
    @test !gd.initialised
    LK.py_gil_release(state)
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
