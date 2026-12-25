# Mutants of S13SWIPYX: swipl_initialize.
T_INIT = ["test/library/test_s13swipyx_swipy.jl"]
TARGETS = T_INIT

P = "packages/swipy/mod_swipl_module.jl"
H = "packages/swipy/hash.jl"
J = "packages/swipy/janus.jl"

MUTANTS = [
    dict(id="SX-1 a non-str argument is skipped", file=P, targets=T_INIT,
         old="            @assert false\n        end\n    end\n\n    janus_statics.api",
         new="            continue\n        end\n    end\n\n    janus_statics.api"),
    dict(id="SX-2 the caller's database is not remembered", file=P, targets=T_INIT,
         old="    swipl_module_state.ldmain = ld\n    return Base.invokelatest(_swipl_initialize_janus, py, gd, ld)::PyObjectPtr",
         new="    return Base.invokelatest(_swipl_initialize_janus, py, gd, ld)::PyObjectPtr"),
    dict(id="SX-3 py_initialize_done is not set", file=P, targets=T_INIT,
         old="    janus_statics.py_initialize_done = true\n    local gd, ld, ok",
         new="    local gd, ld, ok"),
    dict(id="SX-4 success answers NULL", file=P, targets=T_INIT,
         old="    return py.base._Py_TrueStruct\nend\n\n# PORT: mod_swipl.c swipl_initialize",
         new="    return PyObjectPtr(C_NULL)\nend\n\n# PORT: mod_swipl.c swipl_initialize"),
    dict(id="SX-5 the method table gains initialize", file=P, targets=T_INIT,
         old='        PyMethodDef_t(Cstring(C_NULL), C_NULL, 0, Cstring(C_NULL)),     # Sentinel',
         new='        _py_method("initialize", C_NULL, METH_VARARGS, "Initialize SWI-Prolog."),\n        PyMethodDef_t(Cstring(C_NULL), C_NULL, 0, Cstring(C_NULL)),     # Sentinel'),
    dict(id="SX-6 the same object is reported as replaced", file=H, targets=T_INIT,
         old="        if object != obj\n", new="        if true\n"),
    dict(id="SX-7 the replaced object is not stored over", file=H, targets=T_INIT,
         old="            old = object\n            t[name] = obj\n", new="            old = object\n"),
    dict(id="SX-8 a new name is not stored", file=H, targets=T_INIT,
         old="    t[name] = obj\n    return old\nend", new="    return old\nend"),
    dict(id="SX-9 the delayed list is dropped oldest first", file=J, targets=T_INIT,
         old="for o in Iterators.reverse(objects)", new="for o in objects"),
]
