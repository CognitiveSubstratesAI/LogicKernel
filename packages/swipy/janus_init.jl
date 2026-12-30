# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ 96e02ac79f99
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS5, piece P5: records, halt, initialisation, the GIL, the calling scope and module import (janus.c lines
# 417-526, 1560-1887 and 2027-2079). `py_resume`,
# `py_yield`, `py_yield_first`, `py_finalize` and `mod_janus`, which this piece calls, are written by other pieces.
#
# The differences from upstream, cited by number below (janus.jl's differences hold here too):
# (1) the functions of libpython this piece calls are in its own table, `janus_init_api_t`, which holds janus.jl's
#     and mod_swipl.jl's.
# (2) the engine is an argument.
# (3) DIVERGES: a Python `Term` holds the number of an entry of `janus_records`, not the address of the record: the
#     record stays reachable while Python refers to it. A `Term` whose entry is erased, or that another database made,
#     fails to unify. The entries are the database's (`gd.janus_records`), whose term type the records have; `swipl.erase`
#     takes them from the database of the main engine. Pinned by test/library/test_s13janus11_wb.jl.
# (4) DIVERGES: a `PyThreadState` belongs to an OS thread and a Julia task is not tied to one. The task that takes the
#     GIL is made sticky and stays so, and the saved state is resumed only when both the Prolog thread and the OS
#     thread are those that initialised Python; every other call uses `PyGILState_Ensure`. The test "janus GIL: a call
#     from another OS thread than the initialising one" of test_s13janus11_wb.jl settles it (not run).
# (5) DIVERGES: `PyGILState_Ensure` is called `gc_safe`: a task that waits for the GIL must not hold off Julia's
#     garbage collector, which the task that has the GIL may be waiting for. The test "janus GIL: the garbage collector
#     runs while a task waits for the GIL" of test_s13janus11_wb.jl settles it (not run).
# (6) Python is started through `PyConfig` as upstream does (`Argv` is read as Python reads a command line), with two
#     differences. `PyConfig` has no layout to mirror: the kernel holds it as bytes, of which it writes one field,
#     `install_signal_handlers = 0` (byte 16, the fifth `int`, in CPython 3.8 to 3.13), so that Python installs no
#     signal handlers over Julia's. The program name is set by `Py_SetProgramName`, whose value `PyConfig` takes.

# No upstream twin: difference 1.
"The functions and objects of libpython that initialisation, records and module import use."
struct janus_init_api_t
    base::py_api_t
    swipl::mod_swipl_api_t
    PyObject_CallObject::Ptr{Cvoid}
    PyTuple_New::Ptr{Cvoid}
    PyTuple_SetItem::Ptr{Cvoid}
    PyLong_FromLongLong::Ptr{Cvoid}
    PyType_GetFlags::Ptr{Cvoid}
    PyImport_Import::Ptr{Cvoid}
    PyImport_ImportModule::Ptr{Cvoid}
    PyImport_AddModule::Ptr{Cvoid}
    PyModule_GetDict::Ptr{Cvoid}
    PyEval_GetBuiltins::Ptr{Cvoid}
    PyEval_GetGlobals::Ptr{Cvoid}
    PyEval_GetLocals::Ptr{Cvoid}
    PyDict_GetItemString::Ptr{Cvoid}
    PyGILState_Ensure::Ptr{Cvoid}
    PyGILState_Release::Ptr{Cvoid}
    Py_SetProgramName::Ptr{Cvoid}
    PyConfig_InitPythonConfig::Ptr{Cvoid}
    PyConfig_SetArgv::Ptr{Cvoid}
    Py_InitializeFromConfig::Ptr{Cvoid}
    PyConfig_Clear::Ptr{Cvoid}
    _Py_NoneStruct::Ptr{Cvoid}              # the object itself
end

# ORIGINAL: difference 1.
"Look up `janus_init_api_t`'s symbols; `nothing` when libpython or one of the symbols is missing."
function janus_init_load_api()::Union{Nothing, janus_init_api_t}
    swipl = mod_swipl_load_api()
    swipl === nothing && return nothing
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL && continue
        symbols = fieldnames(janus_init_api_t)[3:end]
        addresses = map(s -> PL_dlsym(handle, String(s)), symbols)
        any(==(C_NULL), addresses) && return nothing
        return janus_init_api_t(swipl.base, swipl, addresses...)
    end
    return nothing
end

# ORIGINAL: the table is filled once per process; `nothing` is tried again at the next call.
const janus_init_api_cache = Ref{Union{Nothing, janus_init_api_t}}(nothing)

# ORIGINAL: difference 1.
"The table of this piece, loaded at the first call."
function janus_init_api()::Union{Nothing, janus_init_api_t}
    api = janus_init_api_cache[]
    api !== nothing && return api
    api = janus_init_load_api()
    janus_init_api_cache[] = api
    return api
end

#*******************************
#           MODULES            *
#*******************************

# PORT: janus.c import_options
const import_options = (PL_option_t(:as, OPT_ATOM),)

# ORIGINAL: difference 3 of janus.jl: the module table's key, the text of the atom; `nothing` with the error raised.
"The UTF-8 text of the atom `a`."
function _py_atom_text(ld::PL_local_data{T}, a::T)::Union{Nothing, String} where {T}
    text = PL_atom_mbchars(ld, a, UInt32(REP_UTF8 | CVT_EXCEPTION))
    text === nothing && return nothing
    return String(copy(text[2]))
end

# PORT: janus.c py_register_module
# `options` is 0 where upstream passes NULL. The second value is the module object the table now holds (upstream's
# `*mod`, a borrowed reference), `C_NULL` when the first is false.
"Import the module `name` and put it in the module table, under the `as` name when `options` gives one."
function py_register_module(
    py::py_api_t, ld::PL_local_data{T}, name::term_t, options::term_t, flags::UInt32
)::Tuple{Bool, PyObjectPtr} where {T}
    failed = (false, PyObjectPtr(C_NULL))
    api = janus_init_api()
    api === nothing && return failed
    result = failed
    idobj = get_py_name(py, ld, name, flags)
    idobj == C_NULL && return failed
    as::Union{Nothing, T} = nothing
    ok = true
    if options != 0
        values = PL_scan_options(ld, options, 0, "py_import_options", import_options)
        if values === nothing
            ok = false
        else
            value = values[1]
            value isa T && (as = value)
            if as !== nothing
                key = _py_atom_text(ld, as)
                if key === nothing
                    ok = false
                elseif py_lookup_hashmap(janus_statics.py_module_table, key) != C_NULL
                    as_term = PL_new_term_ref(ld)
                    as_term != 0 && PL_put_atom(ld, as_term, as) &&
                        PL_permission_error(ld, "import_as", "py_module", as_term)
                    ok = false
                end
            end
        end
    end
    if ok && as === nothing
        as = PL_get_atom_ex(ld, name)
        ok = as !== nothing
    end
    if ok && as !== nothing
        key = _py_atom_text(ld, as)
        if key !== nothing
            m = check_error(
                py, ld,
                (@ccall gc_safe = true $(api.PyImport_Import)(
                    idobj::PyObjectPtr
                )::PyObjectPtr)
            )
            if m != C_NULL
                old = py_add_hashmap(janus_statics.py_module_table, key, m)
                @ccall gc_safe = true $(py.Py_DecRef)(old::PyObjectPtr)::Cvoid
                result = (true, m)
            end
        end
    end
    @ccall gc_safe = true $(py.Py_DecRef)(idobj::PyObjectPtr)::Cvoid
    return result
end

# PORT: janus.c get_py_module
"A new reference to the module named `name`, importing it first when needed; `C_NULL` when there is none."
function get_py_module(
    py::py_api_t, ld::PL_local_data{T}, name::term_t
)::PyObjectPtr where {T}
    api = janus_init_api()
    api === nothing && return PyObjectPtr(C_NULL)
    id = PL_get_atom(ld, name)
    id === nothing && return PyObjectPtr(C_NULL)
    if sym_key(id) == sym_key(mk_sym(T, :builtins))
        builtins = @ccall gc_safe = true $(api.PyImport_ImportModule)(
            "builtins"::Cstring
        )::PyObjectPtr
        builtins == C_NULL && check_error(py, ld, PyObjectPtr(C_NULL))
        return builtins
    end
    key = _py_atom_text(ld, id)
    key === nothing && return PyObjectPtr(C_NULL)
    obj = py_lookup_hashmap(janus_statics.py_module_table, key)
    if obj == C_NULL
        rc, obj = py_register_module(py, ld, name, 0, UInt32(0))
        rc || return PyObjectPtr(C_NULL)
    end
    ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), obj)
    return obj
end

# PORT: janus.c py_update_module_cache
"`py_update_module_cache(+Module)`: import the module again."
function py_update_module_cache(ld::PL_local_data, name::term_t)::Bool
    state = py_gil_ensure(ld)
    state === nothing && return false
    py = janus_statics.api
    rc = py !== nothing && py_register_module(py, ld, name, 0, UInt32(CVT_EXCEPTION))[1]
    py_gil_release(state)
    return rc
end

# PORT: janus.c py_import
"`py_import(+Spec, +Options)`: import a module."
function py_import(ld::PL_local_data, spec::term_t, options::term_t)::Bool
    state = py_gil_ensure(ld)
    state === nothing && return false
    py = janus_statics.api
    rc =
        py !== nothing &&
        py_register_module(py, ld, spec, options, UInt32(CVT_EXCEPTION))[1]
    py_gil_release(state)
    return rc
end

#*******************************
#        CALL TARGETS          *
#*******************************

# PORT: janus.c get_py_initial_target
"A new reference to the object or module `t` names; `C_NULL` when it names none (with `error`, `type_error`)."
function get_py_initial_target(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, error::Bool
)::PyObjectPtr where {T}
    target = get_py_obj(py, ld, t, false)
    target == C_NULL || return target
    target = get_py_module(py, ld, t)
    target == C_NULL || return target
    error && PL_type_error(ld, "py_target", t)
    return PyObjectPtr(C_NULL)
end

# PORT: janus.c builtin_function
"A new reference to the builtin function `fname`; `builtins` is its dictionary or `C_NULL`."
function builtin_function(
    py::py_api_t, ld::PL_local_data{T}, builtins::PyObjectPtr, fname::T
)::PyObjectPtr where {T}
    api = janus_init_api()
    api === nothing && return PyObjectPtr(C_NULL)
    builtins == C_NULL && (builtins = ccall(api.PyEval_GetBuiltins, PyObjectPtr, ())) # borrowed
    py_func = PyObjectPtr(C_NULL)
    text = _py_atom_text(ld, fname)
    if text !== nothing
        py_func = @ccall gc_safe = true $(api.PyDict_GetItemString)( # borrowed reference
            builtins::PyObjectPtr, text::Cstring
        )::PyObjectPtr
    end
    if py_func == C_NULL
        if PL_exception(ld, 0) == 0
            fn = PL_new_term_ref(ld)
            fn != 0 && PL_put_atom(ld, fn, fname) &&
                PL_existence_error(ld, "python_builtin", fn)
        end
    else
        ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), py_func)
    end
    return py_func
end

# PORT: janus.c py_scope
# Upstream's branch without `O_PYFRAME`, which it does not define.
"A new reference to the `globals` (when `fname` is that) or `locals` of the Python caller."
function py_scope(py::py_api_t, ld::PL_local_data{T}, fname::T)::PyObjectPtr where {T}
    api = janus_init_api()
    api === nothing && return PyObjectPtr(C_NULL)
    if sym_key(fname) == sym_key(mk_sym(T, :globals))
        py_res = ccall(api.PyEval_GetGlobals, PyObjectPtr, ())
        if py_res == C_NULL                                 # no frame
            m = check_error(
                py, ld,
                @ccall gc_safe = true $(api.PyImport_AddModule)(
                    "__main__"::Cstring
                )::PyObjectPtr
            )
            m == C_NULL && return PyObjectPtr(C_NULL)
            py_res = ccall(api.PyModule_GetDict, PyObjectPtr, (PyObjectPtr,), m)
        end
    else
        py_res = check_error(
            py, ld, (@ccall gc_safe = true $(api.PyEval_GetLocals)(
            )::PyObjectPtr)
        )
    end
    py_res == C_NULL || ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), py_res)
    return py_res
end

#*******************************
#           RECORDS            *
#*******************************

# ORIGINAL: difference 3: the last number handed out to a record of a `Term`, unique in the process; 0 is never one.
const janus_record_last = Threads.Atomic{Int}(0)

# ORIGINAL: difference 3: guards `gd.janus_records` of every database.
const janus_records_lock = ReentrantLock()

# ORIGINAL: C's `static PyObject *con` of `py_term_constructor`.
const py_term_constructor_cache = Ref{PyObjectPtr}(C_NULL)

# PORT: janus.c py_term_constructor
"The class `janus_swi.Term`, `C_NULL` when it cannot be had."
function py_term_constructor(api::janus_init_api_t)::PyObjectPtr
    if py_term_constructor_cache[] == C_NULL
        janus = mod_janus(api.swipl)
        if janus != C_NULL
            py_term_constructor_cache[] = @ccall gc_safe = true $(
                api.base.PyObject_GetAttrString
            )(
                janus::PyObjectPtr, "Term"::Cstring
            )::PyObjectPtr
        end
    end
    return py_term_constructor_cache[]
end

# PORT: janus.c py_record
# Upstream raises the Prolog exception in Python when `PL_record` fails; `PL_record` cannot fail here (a resource error
# is thrown).
"A new `Term` object holding a record of `t`; `C_NULL` with a Python exception when it cannot be made."
function py_record(py::py_api_t, ld::PL_local_data{T}, t::term_t)::PyObjectPtr where {T}
    api = janus_init_api()
    api === nothing && return PyObjectPtr(C_NULL)
    rec = PL_record(ld, t)
    gd = _query_gd(ld)
    number = Threads.atomic_add!(janus_record_last, 1) + 1
    lock(janus_records_lock) do
        gd.janus_records[number] = rec
    end
    r = ccall(api.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), number)
    argv = PyObjectPtr(C_NULL)
    term = PyObjectPtr(C_NULL)
    con = py_term_constructor(api)
    if con != C_NULL
        argv = @ccall gc_safe = true $(api.PyTuple_New)(1::Cssize_t)::PyObjectPtr
        if argv != C_NULL
            ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), r)
            ccall(
                api.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr), argv, 0, r
            )
            term = @ccall gc_safe = true $(api.PyObject_CallObject)(
                con::PyObjectPtr, argv::PyObjectPtr
            )::PyObjectPtr
        end
    end
    @ccall gc_safe = true $(py.Py_DecRef)(r::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(py.Py_DecRef)(argv::PyObjectPtr)::Cvoid
    return term
end

# PORT: janus.c py_unify_record
"Unify `t` with a copy of the term recorded in the `Term` object `obj`."
function py_unify_record(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr
)::Bool where {T}
    r = check_error(
        py, ld,
        @ccall gc_safe = true $(py.PyObject_GetAttrString)(
            obj::PyObjectPtr, "_record"::Cstring
        )::PyObjectPtr
    )
    r == C_NULL && return false
    rc = false
    v = @ccall gc_safe = true $(py.PyLong_AsLongLong)(r::PyObjectPtr)::Clonglong
    if v != 0
        tmp = PL_new_term_ref(ld)
        gd = _query_gd(ld)
        rec = lock(janus_records_lock) do
            return get(gd.janus_records, Int(v), nothing)
        end
        rc =
            tmp != 0 && rec !== nothing && PL_recorded(ld, rec, tmp) &&
            PL_unify(ld, t, tmp)
    end
    @ccall gc_safe = true $(py.Py_DecRef)(r::PyObjectPtr)::Cvoid
    return rc
end

# PORT: janus.c py_free_record
"Erase the record numbered by the Python int `rec`: a new reference to `None`, `C_NULL` when `rec` is no int."
function py_free_record(
    py::py_api_t, ld::PL_local_data{T}, rec::PyObjectPtr
)::PyObjectPtr where {T}
    api = janus_init_api()
    api === nothing && return PyObjectPtr(C_NULL)
    pytype = unsafe_load(Ptr{PyObjectPtr}(rec), 2)          # Py_TYPE: the word at offset 8
    flags = ccall(api.PyType_GetFlags, Culong, (PyObjectPtr,), pytype)
    (flags & (Culong(1) << 24)) == 0 && return PyObjectPtr(C_NULL)  # Py_TPFLAGS_LONG_SUBCLASS
    v = ccall(py.PyLong_AsLongLong, Clonglong, (PyObjectPtr,), rec)
    if v != 0
        gd = _query_gd(ld)
        entry = lock(janus_records_lock) do
            return pop!(gd.janus_records, Int(v), nothing)
        end
        entry === nothing || PL_erase(ld, entry)
    end
    ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), api._Py_NoneStruct)
    return api._Py_NoneStruct
end

# PORT: janus.c py_is_record
"Whether `obj` is a `janus_swi.Term`."
function py_is_record(py::py_api_t, ld::PL_local_data{T}, obj::PyObjectPtr)::Bool where {T}
    api = janus_init_api()
    api === nothing && return false
    cls = @ccall gc_safe = true $(py.PyObject_GetAttrString)(
        obj::PyObjectPtr, "__class__"::Cstring
    )::PyObjectPtr
    rc = cls == py_term_constructor(api)
    @ccall gc_safe = true $(py.Py_DecRef)(cls::PyObjectPtr)::Cvoid
    return rc
end

#*******************************
#	  PROLOG BINDING	*
#*******************************

# PORT: janus.c CVT_TEXT_EX
const CVT_TEXT_EX = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)

# PORT: janus.c py_thread
const py_thread = Ref(0)                    # Prolog thread that initialised Python

# ORIGINAL: difference 4.
const py_os_thread = Ref(0)                 # OS thread it did so on

# ORIGINAL: C's `LOCK()` around the initialisation.
const janus_init_lock = ReentrantLock()

# ORIGINAL: `Py_SetProgramName` keeps the pointer it is given.
const py_program_name = Ref(Cwchar_t[])

# PORT: janus.c py_halt
"The exit hook: finalise Python before the process ends."
function py_halt(rc::Cint, ctx::Ptr{Cvoid})::Cint
    py_finalize()
    return Cint(0)
end

# PORT: janus.c py_thread_exitted
"Forget the thread that initialised Python when it exits."
function py_thread_exitted(
    gd::PL_global_data{T}, ld::PL_local_data{T}, ctx::Nothing
)::Nothing where {T}
    _qlf_Sdprintf!(ld, "Thread $(PL_thread_self()), which created Python has exitted\n")
    py_thread[] = 0
    return nothing
end

# PORT: janus.c py_init
# Without libpython the error is `existence_error(library, 'libpython3.12.so.1.0')` (difference 1 of janus.jl).
"Initialise Python by `janus:py_initialize/0` unless it already is."
function py_init(ld::PL_local_data{T})::Bool where {T}
    janus_statics.py_initialize_done && return true
    if janus_init_api() === nothing
        lib = PL_new_term_ref(ld)
        lib != 0 && PL_put_atom(ld, lib, mk_sym(T, Symbol(PY_LIBRARIES[1]))) &&
            PL_existence_error(ld, "library", lib)
        return false
    end
    gd = _query_gd(ld)
    pred = PL_predicate(ld, "py_initialize", 0, "janus")
    rc = PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pred, 0)
    if rc
        py_thread[] = PL_thread_self()
        py_os_thread[] = Threads.threadid()
        PL_thread_at_exit(gd, ld, py_thread_exitted, nothing, false)
    end
    return rc
end

# ORIGINAL: `PL_get_wchars` as a nul-terminated `wchar_t` string, `nothing` with the error raised.
"The text of `t` as a nul-terminated wide string."
function _py_wchars(ld::PL_local_data, t::term_t)::Union{Nothing, Vector{Cwchar_t}}
    text = PL_get_wchars(ld, t, CVT_TEXT_EX, false)
    text === nothing && return nothing
    wide = Cwchar_t[c % Cwchar_t for c in text]
    push!(wide, 0)
    return wide
end

# ORIGINAL: CPython's `PyStatus`, which its `PyConfig` functions return by value.
"What a `PyConfig` function reports; `_type` is 0 for success."
struct py_status_t
    _type::Cint
    func::Cstring
    err_msg::Cstring
    exitcode::Cint
end

# ORIGINAL: difference 6; CPython's `PyConfig` has 432 bytes in 3.12.
const PY_CONFIG_BYTES = 4096

# ORIGINAL: upstream's `PyConfig` block of `py_initialize_`.
"Initialise Python with the command line `argv` (`PyConfig`); false when Python refuses it."
function _py_initialize_config(
    api::janus_init_api_t, argv::Vector{Vector{Cwchar_t}}
)::Bool
    config = zeros(UInt8, PY_CONFIG_BYTES)
    GC.@preserve argv config begin
        pointers = Ptr{Cwchar_t}[pointer(a) for a in argv]
        push!(pointers, C_NULL)
        p = pointer(config)
        ccall(api.PyConfig_InitPythonConfig, Cvoid, (Ptr{UInt8},), p)
        unsafe_store!(Ptr{Cint}(p + 16), Cint(0))               # install_signal_handlers
        status = ccall(
            api.PyConfig_SetArgv, py_status_t,
            (Ptr{UInt8}, Cssize_t, Ptr{Ptr{Cwchar_t}}), p, length(argv), pointers
        )
        if status._type == 0
            status = @ccall gc_safe = true $(api.Py_InitializeFromConfig)(
                p::Ptr{UInt8}
            )::py_status_t
        end
        ccall(api.PyConfig_Clear, Cvoid, (Ptr{UInt8},), p)
        return status._type == 0
    end
end

# PORT: janus.c py_initialize_
"`py_initialize_(+Program, +Argv, +Options)`: start the Python interpreter; false when it already runs."
function py_initialize_(
    ld::PL_local_data{T}, prog::term_t, Argv::term_t, options::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, Argv)
    head = PL_new_term_ref(ld)
    api = janus_init_api()
    api === nothing && return false
    return lock(janus_init_lock) do
        janus_statics.py_initialize_done && return false
        pname = _py_wchars(ld, prog)
        pname === nothing && return false
        type, argc = PL_skip_list(ld, Argv)
        if type != PL_LIST
            PL_type_error(ld, "list", Argv)
            return false
        end
        argv = Vector{Cwchar_t}[]
        for _ in 1:argc
            PL_get_list_ex(ld, tail, head, tail) || return false
            arg = _py_wchars(ld, head)
            arg === nothing && return false
            push!(argv, arg)
        end
        py_program_name[] = pname
        janus_statics.api = api.base
        ccall(api.Py_SetProgramName, Cvoid, (Ptr{Cwchar_t},), py_program_name[])
        if !_py_initialize_config(api, argv)
            PL_warning(_query_gd(ld), ld, "Python initialization failed")
            return false
        end
        py_yield_first(api.base)
        janus_statics.py_initialize_done = true
        PL_exit_hook(_query_gd(ld), @cfunction(py_halt, Cint, (Cint, Ptr{Cvoid})), C_NULL)
        return true
    end
end

#*******************************
#             GIL              *
#*******************************

# ORIGINAL: C has one database per process. Here the interpreter outlives the database that started it, and a call back
# into Prolog must reach the database that calls Python now, not the one that registered `_swipl`.
"Let the entries of `_swipl` serve the database of `ld`."
function _py_serve_database!(ld::PL_local_data{T})::Nothing where {T}
    served = swipl_module_state.ldmain
    if !(served isa PL_local_data{T} && served.GD === ld.GD)
        swipl_module_state.ldmain = ld
    end
    return nothing
end

# PORT: janus.c py_gil_ensure
"Take the GIL, initialising Python first when needed; `nothing`, with the error raised, when that fails."
function py_gil_ensure(ld::PL_local_data)::Union{Nothing, py_gil_state}
    self = PL_thread_self()
    py_init(ld) || return nothing
    api = janus_init_api()
    api === nothing && return nothing
    current_task().sticky = true                            # difference 4
    use_gil = self != py_thread[] || Threads.threadid() != py_os_thread[]
    state = if use_gil
        gil = @ccall gc_safe = true $(api.PyGILState_Ensure)()::Cint    # difference 5
        py_gil_state(gil, true)
    else
        py_resume(api.base, py_gil_state(0, false))
    end
    janus_statics.py_gil_thread = self
    _py_serve_database!(ld)
    isempty(janus_statics.delayed) || delayed_decref(api.base)
    return state
end

# PORT: janus.c py_gil_release
"Give the GIL back as `py_gil_ensure` found it."
function py_gil_release(state::py_gil_state)::Nothing
    api = janus_init_api()
    api === nothing && return nothing
    janus_statics.py_gil_thread = 0
    if state.use_gil
        @ccall gc_safe = true $(api.PyGILState_Release)(state.gil::Cint)::Cvoid
    else
        py_yield(api.base, state)
    end
    return nothing
end

# ORIGINAL (S13JANREC): no Julia exception is a C control path, so upstream's functions reach their `py_gil_release` always. Here one that leaves
# such a function past it would keep the GIL for good, and the next thread to call Python would wait for ever. The process that has ended
# (`ProcessEnded`) has no interpreter to give it back to.
"Call `f(state, args...)`, which gives back the GIL `py_gil_ensure` took as `state`; when a Julia exception leaves `f`, give it back here and pass the exception on."
function _py_holding_gil(f::F, state::py_gil_state, args...)::Bool where {F}
    try
        return f(state, args...)
    catch e
        e isa ProcessEnded || py_gil_release(state)
        rethrow()
    end
end
