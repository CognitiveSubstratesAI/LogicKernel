# ORIGINAL: no swipl-devel counterpart. The part of a Python program that loads Prolog (the pip package of packages/swipy,
# compiled with PYTHON_PACKAGE): there the interpreter runs, and the module `_swipl` is made, before `swipl_initialize` is
# called. Included by test/library/test_s13swipyx_swipy.jl and test_s13swp5_swipy.jl.

"The function `name` of libpython."
function _ph_symbol(name::String)::Ptr{Cvoid}
    for library in LK.PY_LIBRARIES
        handle = LK.PL_dlopen(library, LK.RTLD_NOW | LK.RTLD_GLOBAL)
        handle == C_NULL || return LK.PL_dlsym(handle, name)
    end
    return error("no libpython among $(LK.PY_LIBRARIES)")
end

"Run Python source; whether it raised nothing."
_ph_run(code::String)::Bool =
    ccall(_ph_symbol("PyRun_SimpleString"), Cint, (Cstring,), code) == 0

"""
Call `f(py)` as Python code of the host program: Python runs, this thread holds the GIL, `_swipl` is loaded and serves the
database of `ld`, and `janus_swi` can be imported. The process may have a Python that an earlier test file started; it is
used then. Python runs on afterwards.
"""
function py_host(f, ld)
    py = LK.mod_swipl_module_load_api()
    current_task().sticky = true                    # the GIL belongs to the OS thread
    running = ccall(_ph_symbol("Py_IsInitialized"), Cint, ()) != 0
    state = nothing
    if running
        LK.janus_statics.py_initialize_done = true
        state = LK.py_gil_ensure(ld)::LK.py_gil_state   # as the thread that started it, where this is that one
    else
        init = LK.mod_swipl_module_inittab(py, ld)
        ccall(
            _ph_symbol("PyImport_AppendInittab"), Cint, (Cstring, Ptr{Cvoid}), "_swipl",
            init
        )
        ccall(_ph_symbol("Py_InitializeEx"), Cvoid, (Cint,), 0)
    end
    LK.janus_statics.api = py.base.base
    try
        dir = abspath(joinpath(@__DIR__, "..", "..", "packages", "swipy", "python"))
        code = "import sys\nsys.path.insert(0, $(repr(dir)))\nimport _swipl\n"
        _ph_run(code) || error("Python cannot import _swipl")
        LK.janus_statics.py_initialize_done = true  # a later database finds Python running, as after swipl_initialize
        return f(py)
    finally
        if state !== nothing
            LK.py_gil_release(state)
        else
            ccall(_ph_symbol("PyEval_SaveThread"), Ptr{Cvoid}, ())
        end
    end
end
