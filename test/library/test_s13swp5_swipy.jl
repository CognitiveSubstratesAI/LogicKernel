# ORIGINAL: S13SWP5 — `swipl.next_solution` and `swipl.close_query` of `_swipl` on a task that has no engine
# (difference 4 of packages/swipy/mod_swipl_module.jl). NOT RUN when written (edit-only). Needs libpython3.12.so.1.0.
# The C has no such answer: it calls PL_next_solution / PL_cut_query with whatever engine the thread has; the pinned
# text is the one the C gives for PL_S_NOT_INNER (both entries name next_solution there too).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# `janus.py` lives beside the package, not on Python's path until library(janus) has added it
function _s5_add_python_path()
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

# the argument tuple `([fid, qid, av, keep],)` of the two methods; the list is returned to read it back
function _s5_args(py, state::NTuple{4, Int})
    list = ccall(py.PyList_New, LK.PyObjectPtr, (Cssize_t,), 4)
    for (i, v) in enumerate(state)
        obj = ccall(py.base.PyLong_FromLongLong, LK.PyObjectPtr, (Clonglong,), v)
        ccall(
            py.PyList_SetItem,
            Cint,
            (LK.PyObjectPtr, Cssize_t, LK.PyObjectPtr),
            list,
            i - 1,
            obj
        )
    end
    args = ccall(py.base.PyTuple_New, LK.PyObjectPtr, (Cssize_t,), 1)
    ccall(
        py.base.PyTuple_SetItem,
        Cint,
        (LK.PyObjectPtr, Cssize_t, LK.PyObjectPtr),
        args,
        0,
        list
    )
    return args, list
end

# the pending Python exception's `str()`, cleared; `nothing` when there is none
function _s5_error_text()
    api = LK.janus_statics.api
    type, value, stack = Ref{LK.PyObjectPtr}(C_NULL),
    Ref{LK.PyObjectPtr}(C_NULL),
    Ref{LK.PyObjectPtr}(C_NULL)
    ccall(
        api.PyErr_Fetch, Cvoid,
        (Ref{LK.PyObjectPtr}, Ref{LK.PyObjectPtr}, Ref{LK.PyObjectPtr}), type, value, stack
    )
    value[] == C_NULL && return nothing
    str = ccall(api.PyObject_Str, LK.PyObjectPtr, (LK.PyObjectPtr,), value[])
    str == C_NULL && return nothing
    p = ccall(
        api.PyUnicode_AsUTF8AndSize,
        Ptr{UInt8},
        (LK.PyObjectPtr, Ptr{Cssize_t}),
        str,
        C_NULL
    )
    return p == C_NULL ? nothing : unsafe_string(p)
end

@testset "_swipl on a task without an engine: not inner query [$(nameof(_S5))]" begin
    gd = LK.PL_global_data{_S5}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_S5}(gd)
    state = LK.py_gil_ensure(ld)
    @test state !== nothing
    @test _s5_add_python_path()
    py = LK.mod_swipl_module_load_api()
    @test py !== nothing
    text = "swipl.next_solution(): not inner query"
    for entry in (LK.swipl_next_solution, LK.swipl_close_query)
        args, list = _s5_args(py, (0, 7, 0, 0))
        out, engine = fetch(
            @async (entry(py, ld, LK.PyObjectPtr(C_NULL), args), LK.GET_LD(gd))
        )
        @test engine === nothing
        @test out == C_NULL
        @test _s5_error_text() == text
        # the query stays open in the state list: its qid is not set to 0
        qid = ccall(py.PyList_GetItem, LK.PyObjectPtr, (LK.PyObjectPtr, Cssize_t), list, 1)
        @test ccall(py.base.base.PyLong_AsLongLong, Clonglong, (LK.PyObjectPtr,), qid) == 7
        ccall(py.base.base.Py_DecRef, Cvoid, (LK.PyObjectPtr,), args)
    end
    LK.py_gil_release(state)
end
