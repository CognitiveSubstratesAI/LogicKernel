# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ b0356a16284b
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS1, first piece: the types, the process state, the Python object blob, the delayed reference drop and the
# conversion of a Python exception into a Prolog one (janus.c lines 35-416 and 529-608, and the type of hash.c's table, whose operations are in hash.jl).
# py_gil_ensure, py_gil_release, py_unify and py_unify_constant, which this piece calls, are written by the later
# pieces.
#
# The differences from upstream, cited by number below:
# (1) libpython is opened when first needed (`py_load_api`) and called through the addresses `dlsym` returns, so
#     LogicKernel loads on a machine without Python. A macro or inline function of Python.h is the exported function that
#     does the same (`Py_INCREF` is `Py_IncRef`).
# (2) the C statics for atoms and functors do not exist: one is made where it is used. So the engine is an argument.
# (3) hash.c's `htable` is a `Dict` (`py_new_hashmap` is its constructor, `py_free_hashmap` is `empty!`; `rehash` and
#     `MurmurHashAligned2` are the Dict's own), keyed by the module name's text: atoms belong to one database, the Python
#     interpreter to the process. So no atom reference is held for a key. A caller sees the answers of `py_add_hashmap`
#     and `py_lookup_hashmap` only: nothing walks the table in an order. A failed allocation is Julia's OutOfMemoryError,
#     not `resource_error(memory)`.
# (4) the lock-free list `delayed` of `py_delayed` cells is a `Vector` behind a lock.

# No upstream twin: C's `PyObject *`; `C_NULL` is C's `NULL`.
const PyObjectPtr = Ptr{Cvoid}

# ORIGINAL: the library names tried, in order (upstream links libpython when it is built).
const PY_LIBRARIES = ("libpython3.12.so.1.0",)

# ORIGINAL: the addresses of the functions of libpython that are called (difference 1). A later piece adds its own.
"The functions of libpython this library calls."
struct py_api_t
    PyGILState_Check::Ptr{Cvoid}
    Py_IncRef::Ptr{Cvoid}
    Py_DecRef::Ptr{Cvoid}
    PyObject_GetAttrString::Ptr{Cvoid}
    PyUnicode_AsUTF8AndSize::Ptr{Cvoid}
    PyUnicode_FromString::Ptr{Cvoid}
    PyErr_Occurred::Ptr{Cvoid}
    PyErr_Fetch::Ptr{Cvoid}
    PyLong_AsLongLong::Ptr{Cvoid}
    # janus_unify.jl
    PyImport_Import::Ptr{Cvoid}
    PyObject_IsInstance::Ptr{Cvoid}
    PyObject_Str::Ptr{Cvoid}
    PyObject_CallObject::Ptr{Cvoid}
    PyObject_GetIter::Ptr{Cvoid}
    PyLong_AsLong::Ptr{Cvoid}
    PyLong_AsLongLongAndOverflow::Ptr{Cvoid}
    PyFloat_AsDouble::Ptr{Cvoid}
    PyEval_GetBuiltins::Ptr{Cvoid}
    PyDict_GetItemString::Ptr{Cvoid}
    PyDict_Next::Ptr{Cvoid}
    PyDict_Size::Ptr{Cvoid}
    PyTuple_New::Ptr{Cvoid}
    PyTuple_SetItem::Ptr{Cvoid}
    PyTuple_Size::Ptr{Cvoid}
    PyTuple_GetItem::Ptr{Cvoid}
    PySequence_Check::Ptr{Cvoid}
    PySequence_Size::Ptr{Cvoid}
    PySequence_GetItem::Ptr{Cvoid}
    PyIter_Check::Ptr{Cvoid}
    PyIter_Next::Ptr{Cvoid}
    PyUnicode_AsWideCharString::Ptr{Cvoid}
    PyMem_Free::Ptr{Cvoid}
    PyErr_Clear::Ptr{Cvoid}
    PyType_GetFlags::Ptr{Cvoid}
    PyType_IsSubtype::Ptr{Cvoid}
    # janus_from_prolog.jl
    PyBool_FromLong::Ptr{Cvoid}
    PyDict_New::Ptr{Cvoid}
    PyDict_SetItem::Ptr{Cvoid}
    PyDict_SetItemString::Ptr{Cvoid}
    PyFloat_FromDouble::Ptr{Cvoid}
    PyList_New::Ptr{Cvoid}
    PyList_SetItem::Ptr{Cvoid}
    PyLong_FromLongLong::Ptr{Cvoid}
    PyLong_FromString::Ptr{Cvoid}
    PySet_Add::Ptr{Cvoid}
    PySet_New::Ptr{Cvoid}
    PyUnicode_FromStringAndSize::Ptr{Cvoid}
    # the addresses of objects
    _Py_NoneStruct::Ptr{Cvoid}
    PyLong_Type::Ptr{Cvoid}
    PyBool_Type::Ptr{Cvoid}
    PyFloat_Type::Ptr{Cvoid}
    PyUnicode_Type::Ptr{Cvoid}
    PyTuple_Type::Ptr{Cvoid}
    PySet_Type::Ptr{Cvoid}
end

# ORIGINAL: difference 1.
"Open libpython and look up `py_api_t`'s functions; `nothing` when no library or one of the functions is missing."
function py_load_api()::Union{Nothing, py_api_t}
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)    # extension modules resolve against libpython
        handle == C_NULL && continue
        addresses = Ptr{Cvoid}[PL_dlsym(handle, String(s)) for s in fieldnames(py_api_t)]
        any(==(C_NULL), addresses) && return nothing
        return py_api_t(addresses...)
    end
    return nothing
end

# PORT: janus.c py_gil_state
"What `py_gil_ensure` did, for `py_gil_release`."
struct py_gil_state
    gil::Cint           # PyGILState_STATE
    use_gil::Bool
end

# ORIGINAL: janus.c's static variables, one set per process as the Python interpreter is.
"The process-wide state of the interface to Python."
mutable struct janus_statics_t
    api::Union{Nothing, py_api_t}
    py_initialize_done::Bool
    py_module_initialize_done::Bool
    py_finalizing::Bool
    py_gil_thread::Int                          # Prolog thread that owns the GIL
    debuglevel::Int
    delayed::Vector{PyObjectPtr}                # difference 4
    delayed_lock::ReentrantLock
    py_module_table::Dict{String, PyObjectPtr}  # difference 3
end

# ORIGINAL: the one instance of the state.
const janus_statics = janus_statics_t(
    nothing, false, false, false, 0, 0, PyObjectPtr[], ReentrantLock(),
    Dict{String, PyObjectPtr}()
)

# PORT: janus.c PYU_SMASK
const PYU_SMASK = 0x0003        # Mask for types
# PORT: janus.c PYU_ATOM
const PYU_ATOM = 0x0000         # Unify text as Prolog atom
# PORT: janus.c PYU_STRING
const PYU_STRING = 0x0001       # Unify text as Prolog string
# PORT: janus.c PYU_CODES
const PYU_CODES = 0x0002        # Unify text as Prolog code list
# PORT: janus.c PYU_CHARS
const PYU_CHARS = 0x0003        # Unify text as Prolog char list
# PORT: janus.c PYU_OBJ
const PYU_OBJ = 0x0004          # Unify as object
# PORT: janus.c PYU_CURL
const PYU_CURL = 0x0008         # Unify dict as {...}
# PORT: janus.c PYU_ERROR
const PYU_ERROR = 0x0010        # Inside check_error()

#*******************************
#          DEBUGGING           *
#*******************************

# PORT: janus.c py_debug
"`py_debug(+Level)`: set the debug level."
function py_debug(ld::PL_local_data{T}, level::term_t)::Bool where {T}
    n = PL_get_integer_ex(ld, level)
    n === nothing && return false
    janus_statics.debuglevel = n
    return true
end

#*******************************
#             BLOB             *
#*******************************

# PORT: janus.c delayed_decref
"Drop the references that were queued by `MyPy_DECREF`; the caller holds the GIL."
function delayed_decref(py::py_api_t)::Int
    objects = lock(janus_statics.delayed_lock) do
        taken = janus_statics.delayed
        janus_statics.delayed = PyObjectPtr[]
        return taken
    end
    for o in Iterators.reverse(objects)          # the list's head first: the last one queued
        ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), o)
    end
    return 0
end

# PORT: janus.c MyPy_DECREF
"Drop a reference to `o`, or queue it for the next `py_gil_ensure` when this thread does not hold the GIL."
function MyPy_DECREF(py::py_api_t, o::PyObjectPtr)::Nothing
    if ccall(py.PyGILState_Check, Cint, ()) != 0
        ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), o)
    else
        lock(janus_statics.delayed_lock) do
            push!(janus_statics.delayed, o)
        end
    end
    return nothing
end

# ORIGINAL: C's `PL_blob_data` of a `py` blob: the payload is the 8 bytes of the pointer (the C's is the pointer itself).
"The object pointer held by the `py` blob atom `symbol`, `C_NULL` when there is none."
function _py_blob_object(atoms::atoms_t, symbol::word)::PyObjectPtr
    data, len, _ = PL_blob_data(atoms, symbol)
    (data === nothing || len != sizeof(UInt)) && return C_NULL
    return PyObjectPtr(reinterpret(UInt, data[1:sizeof(UInt)])[1])
end

# PORT: janus.c release_python_object
"The `release` hook of `PY_OBJECT`: the atom is reclaimed, drop its reference."
function release_python_object(ld::PL_local_data, symbol::word)::Bool
    obj = _py_blob_object(ld.atoms, symbol)
    py = janus_statics.api
    obj != C_NULL && py !== nothing && MyPy_DECREF(py, obj)
    return true
end

# PORT: janus.c compare_python_object
"The `compare` hook of `PY_OBJECT`: by address."
function compare_python_object(ld::PL_local_data, a::word, b::word)::Int
    obj1 = _py_blob_object(ld.atoms, a)
    obj2 = _py_blob_object(ld.atoms, b)
    return if UInt(obj1) > UInt(obj2)
        1
    elseif UInt(obj1) < UInt(obj2)
        -1
    else
        0
    end
end

# PORT: janus.c write_python_object
# Writes `<py>(Ref,Class)`. The first two characters must be the name of the blob type: `read_term/2,3` finds the object
# again with the option blob(resolve). The GIL is not taken while another thread holds it.
"The `write` hook of `PY_OBJECT`."
function write_python_object(
    ld::PL_local_data, s::IOSTREAM, symbol::word, flags::Int
)::Bool
    obj = _py_blob_object(ld.atoms, symbol)
    if obj == C_NULL
        Sfprintf(s, "<py>(0x0,freed)")
        return true
    end
    state = janus_statics.py_gil_thread == 0 ? py_gil_ensure(ld) : nothing
    py = janus_statics.api
    if state !== nothing && py !== nothing
        cname = PyObjectPtr(C_NULL)
        name = "noclass"
        cls = ccall(
            py.PyObject_GetAttrString, PyObjectPtr, (PyObjectPtr, Cstring), obj, "__class__"
        )
        if cls != C_NULL
            cname = ccall(
                py.PyObject_GetAttrString, PyObjectPtr, (PyObjectPtr, Cstring), cls,
                "__name__"
            )
            if cname != C_NULL
                p = ccall(
                    py.PyUnicode_AsUTF8AndSize, Ptr{UInt8}, (PyObjectPtr, Ptr{Cssize_t}),
                    cname, C_NULL
                )
                p != C_NULL && (name = unsafe_string(p))
            end
        end
        SfprintfX(s, "<py>(%p,%UAs)", UInt64(UInt(obj)), name)
        ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), cls)
        ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), cname)
        py_gil_release(state)
    else
        SfprintfX(s, "<py>(%p,no_gil)", UInt64(UInt(obj)))
    end
    return true
end

# PORT: janus.c acquire_python_object
"The `acquire` hook of `PY_OBJECT`: a new blob atom holds a reference."
function acquire_python_object(data::AbstractVector{UInt8}, symbol::word)::Nothing
    py = janus_statics.api
    py === nothing && return nothing
    obj = PyObjectPtr(reinterpret(UInt, data[1:sizeof(UInt)])[1])
    ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), obj)
    return nothing
end

# PORT: janus.c PY_OBJECT
const PY_OBJECT = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_NOCOPY,
    "py",
    release_python_object,
    compare_python_object,
    write_python_object,
    acquire_python_object,
    nothing,
    nothing
)

# PORT: janus.c unify_py_obj
"Unify `t` with the blob of the Python object `obj`."
function unify_py_obj(
    ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr
)::Bool where {T}
    bytes = collect(reinterpret(UInt8, UInt[UInt(obj)]))
    return PL_unify_blob(ld, t, bytes, length(bytes), PY_OBJECT)
end

# PORT: janus.c get_py_obj
"A new reference to the object of the `py` blob `t`; `C_NULL` when `t` is none (with `error`, an exception is raised)."
function get_py_obj(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, error::Bool
)::PyObjectPtr where {T}
    blob = PL_get_blob(ld, t)
    if blob !== nothing && blob[3] === PY_OBJECT
        data, size, _ = blob
        if size != 0
            obj = PyObjectPtr(reinterpret(UInt, data[1:sizeof(UInt)])[1])
            ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), obj)
            return obj
        end
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :py_object), t)
        return C_NULL
    end
    error && PL_error(ld, ERR_TYPE, mk_sym(T, :py_object), t)
    return C_NULL
end

# PORT: janus.c get_py_name
"A new Python string of the text of `name` (atom, or as `flags` adds), `C_NULL` when there is none."
function get_py_name(
    py::py_api_t, ld::PL_local_data{T}, name::term_t, flags::UInt32
)::PyObjectPtr where {T}
    idname = PL_get_chars(ld, name, CVT_ATOM | flags)
    idname === nothing && return C_NULL
    text = push!(copy(idname), 0x00)            # the C string ends at its first 0 byte, as upstream's
    id = GC.@preserve text ccall(
        py.PyUnicode_FromString, PyObjectPtr, (Ptr{UInt8},), pointer(text)
    )
    return check_error(py, ld, id)
end

#*******************************
#            ERRORS            *
#*******************************

# PORT: janus.c propagate_sys_exit
"Python raised `SystemExit`: halt Prolog with the same status."
function propagate_sys_exit(ld::PL_local_data{T}, code::Int)::Nothing where {T}
    PL_halt(_query_gd(ld), ld, code | PL_HALT_WITH_EXCEPTION)
    return nothing
end

# PORT: janus.c propagate_keyboard_interrupt
"Raise `unwind(keyboard_interrupt)`; false when that could not be done."
function propagate_keyboard_interrupt(ld::PL_local_data{T})::Bool where {T}
    ex = PL_new_term_ref(ld)
    a = PL_new_term_ref(ld)
    if ex != 0 && a != 0 &&
        PL_put_atom(ld, a, mk_sym(T, :keyboard_interrupt)) &&
        PL_cons_functor(ld, ex, PL_new_functor(ld, mk_sym(T, :unwind), 1), a)
        PL_raise_exception(ld, ex)
        return true
    end
    return false
end

# PORT: janus.c check_error
# Returns `obj` when Python has no exception; else raises error(python_error(Class, Value), context(_, python_stack(S)))
# and returns `C_NULL`.
"Turn a pending Python exception into a Prolog exception."
function check_error(
    py::py_api_t, ld::PL_local_data{T}, obj::PyObjectPtr
)::PyObjectPtr where {T}
    ccall(py.PyErr_Occurred, PyObjectPtr, ()) == C_NULL && return obj
    rtype = Ref{PyObjectPtr}(C_NULL)
    rvalue = Ref{PyObjectPtr}(C_NULL)
    rstack = Ref{PyObjectPtr}(C_NULL)
    ccall(
        py.PyErr_Fetch, Cvoid,
        (Ref{PyObjectPtr}, Ref{PyObjectPtr}, Ref{PyObjectPtr}), rtype, rvalue, rstack
    )
    type, value, stack = rtype[], rvalue[], rstack[]
    error_type::Union{Nothing, String} = nothing
    tname = ccall(
        py.PyObject_GetAttrString, PyObjectPtr, (PyObjectPtr, Cstring), type, "__name__"
    )
    if tname != C_NULL
        p = ccall(
            py.PyUnicode_AsUTF8AndSize, Ptr{UInt8}, (PyObjectPtr, Ptr{Cssize_t}), tname,
            C_NULL
        )
        p != C_NULL && (error_type = unsafe_string(p))
    end
    if error_type !== nothing
        if error_type == "SystemExit"
            exit_code = ccall(
                py.PyObject_GetAttrString, PyObjectPtr, (PyObjectPtr, Cstring), value,
                "code"
            )
            if exit_code != C_NULL
                code = ccall(py.PyLong_AsLongLong, Clonglong, (PyObjectPtr,), exit_code)
                if code != 0
                    propagate_sys_exit(ld, Int(code % Cint))
                    ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), tname)
                    return C_NULL
                end
            end
        end
        if error_type == "KeyboardInterrupt"
            propagate_keyboard_interrupt(ld) && return C_NULL
        end
    end
    t = PL_new_term_ref(ld)
    av = PL_new_term_refs(ld, 2)
    ctx = PL_new_term_ref(ld)
    if stack != C_NULL
        if !py_unify(py, ld, ctx, stack, PYU_ERROR) ||
            !PL_cons_functor_v(
                ld, ctx, PL_new_functor(ld, mk_sym(T, :python_stack), 1), ctx
            ) ||
            !PL_cons_functor(
                ld, ctx, PL_new_functor(ld, mk_sym(T, :context), 2), t, ctx
            )
            return C_NULL
        end
        PL_put_variable(ld, t)
    end
    if error_type !== nothing &&
        PL_unify_chars(ld, av + 0, PL_ATOM | Int(REP_UTF8), -1, codeunits(error_type)) &&
        (
            if value != C_NULL
                py_unify(py, ld, av + 1, value, PYU_ERROR)
            else
                py_unify_constant(ld, av + 1, mk_sym(T, :none))
            end
        ) &&
        PL_cons_functor_v(ld, t, PL_new_functor(ld, mk_sym(T, :python_error), 2), av) &&
        PL_cons_functor(ld, t, PL_new_functor(ld, mk_sym(T, :error), 2), t, ctx)
        PL_raise_exception(ld, t)
    end
    ccall(py.Py_DecRef, Cvoid, (PyObjectPtr,), tname)
    return C_NULL
end
