# UPSTREAM: swipl-devel packages/swipy/janus/mod_swipl.c @ d554b7d5d28d
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2025, SWI-Prolog Solutions b.v.
#
# S13JANUS9, piece P9: queries, engines, erase and the `_swipl` module (mod_swipl.c lines 424-759). janus.jl and
# mod_swipl.jl come before it; `py_free_record`, which this piece calls, is written by the records piece.
#
# `swipl_initialize` is compiled upstream only under `PYTHON_PACKAGE`, the pip package in which Python is the host
# process and starts Prolog. The function is here; see difference 8 for what of that build cannot apply.
#
# The differences from upstream, cited by number below (mod_swipl.jl's hold here too):
# (1) the functions of libpython this piece calls are in its own table, `mod_swipl_module_api_t`, which holds
#     mod_swipl.jl's.
# (2) the engine is an argument, as in mod_swipl.jl: a function gets the local data of the database it serves.
# (3) `swipl.open_query` builds the Python error while the engine is still attached; the C detaches it first. Here the
#     exception is read through the local data, which belongs to the engine that the detach gives up.
# (4) `swipl.next_solution` and `swipl.close_query` on a task that has no engine raise the "not inner query" error.
# (5) `swipl.apply_once` and `swipl.cmd` on a task that has no engine raise a `PrologError`; the C does not test for one.
# (6) a Julia exception must not unwind through CPython's frames: each entry turns it into a `PrologError`.
# (7) the method table and the module definition are built in Julia memory with `@cfunction` entries, which exist
#     only at run time; `mod_swipl_module_inittab` sets them up and returns `PyInit__swipl` for the registration.
# (8) DIVERGES: LogicKernel is hosted by Julia and a Python process cannot load it, so the method table is that of the
#     build without `PYTHON_PACKAGE`: it has no "initialize" entry (test/library/test_s13swipyx_swipy.jl, not run).
#     `swipl_initialize` takes the local data of the database when there is one (`PL_initialise!` then answers true at
#     once) and makes a database of `DefaultTerm` when there is none.

# No upstream twin: difference 1.
"The functions of libpython the query, engine and module functions of `_swipl` use."
struct mod_swipl_module_api_t
    base::mod_swipl_api_t
    PyList_New::Ptr{Cvoid}
    PyList_Size::Ptr{Cvoid}
    PyList_GetItem::Ptr{Cvoid}
    PyList_SetItem::Ptr{Cvoid}
    PyModule_Create2::Ptr{Cvoid}
end

# ORIGINAL: difference 1.
"Look up `mod_swipl_module_api_t`'s symbols; `nothing` when libpython or one of the symbols is missing."
function mod_swipl_module_load_api()::Union{Nothing, mod_swipl_module_api_t}
    base = mod_swipl_load_api()
    base === nothing && return nothing
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL && continue
        symbols = fieldnames(mod_swipl_module_api_t)[2:end]
        addresses = map(s -> PL_dlsym(handle, String(s)), symbols)
        any(==(C_NULL), addresses) && return nothing
        return mod_swipl_module_api_t(base, addresses...)
    end
    return nothing
end

# ORIGINAL: C's `Py_RETURN_NONE` macro.
"A new reference to `None`."
function _py_return_none(py::mod_swipl_api_t)::PyObjectPtr
    ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), py._Py_NoneStruct)
    return py._Py_NoneStruct
end

# ORIGINAL: C's `PyList_Check` and `PyLong_Check` macros (`Py_TPFLAGS_LIST_SUBCLASS`, `Py_TPFLAGS_LONG_SUBCLASS`).
"Do the flags of the type of `o` have bit `bit`?"
function _py_type_has_flag(py::mod_swipl_api_t, o::PyObjectPtr, bit::Int)::Bool
    flags = ccall(py.PyType_GetFlags, Culong, (PyObjectPtr,), _py_type(o))
    return flags & (Culong(1) << bit) != 0
end

# PORT: mod_swipl.c tuple_set_int
"Store the integer `val` as element `i` of the Python list `tuple`."
function tuple_set_int(
    py::mod_swipl_module_api_t, i::Int, tuple::PyObjectPtr, val::Int
)::Nothing
    v = ccall(py.base.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), val)
    ccall(py.base.base.Py_IncRef, Cvoid, (PyObjectPtr,), v)
    ccall(py.PyList_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr), tuple, i, v)
    return nothing
end

# PORT: mod_swipl.c STATE_LIST_LENGTH
const STATE_LIST_LENGTH = 4     # fid,qid,av,keep

# PORT: mod_swipl.c swipl_open_query
# DIVERGES: difference 3. No test pins it.
"`swipl.open_query(query, bindings, keep)`: the state list `[fid, qid, av, keep]` of an open `py_call_string/3`."
function swipl_open_query(
    py::mod_swipl_module_api_t, ldmain::PL_local_data{T}, self::PyObjectPtr,
    args::PyObjectPtr
)::PyObjectPtr where {T}
    out = PyObjectPtr(C_NULL)
    pym = py.base
    arity = Int(ccall(pym.PyTuple_Size, Cssize_t, (PyObjectPtr,), args))

    if arity == 0 || arity > 3
        exc = unsafe_load(Ptr{PyObjectPtr}(pym.PyExc_TypeError))
        @ccall gc_safe = true $(pym.PyErr_SetString)(
            exc::PyObjectPtr,
            "swipl.call(query,bindings,keep) takes 1..3 arguments"::Cstring
        )::Cvoid
        return PyObjectPtr(C_NULL)
    end

    if PL_thread_attach_engine(ldmain) == -1
        Py_SetPrologErrorFromChars(pym, "Cannot create thread")
        return PyObjectPtr(C_NULL)
    end
    gd = _query_gd(ldmain)
    ld = GET_LD(gd)::PL_local_data{T}

    pred = PL_predicate(ld, "py_call_string", 3, "janus")
    user = PL_new_module(ld, mk_sym(T, :user))

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 3)

        query = ccall(
            pym.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0
        )
        if py_unify(pym.base, ld, av + 0, query, 0x0000) &&
            unify_input(pym, ld, av + 1, arity, args)
            qid = PL_open_query(
                gd, ld, user, PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS, pred, av
            )

            out = @ccall gc_safe = true $(py.PyList_New)(
                STATE_LIST_LENGTH::Cssize_t
            )::PyObjectPtr
            tuple_set_int(py, 0, out, Int(fid))
            tuple_set_int(py, 1, out, Int(qid))
            tuple_set_int(py, 2, out, Int(av))
            tuple_set_int(py, 3, out, Int(keep_bindings(pym, args)))

            return out
        end
    end

    Py_SetPrologError(pym, ld, PL_exception(ld, 0))
    PL_thread_destroy_engine()
    return PyObjectPtr(C_NULL)
end

# PORT: mod_swipl.c Py_GetInt64Arg
"Element `i` of the list `tp` as an integer; `nothing` with a Python `TypeError` set."
function Py_GetInt64Arg(
    py::mod_swipl_module_api_t, i::Int, tp::PyObjectPtr
)::Union{Nothing, Int}
    pym = py.base
    arg = ccall(py.PyList_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), tp, i)
    if !_py_type_has_flag(pym, arg, 24)
        exc = unsafe_load(Ptr{PyObjectPtr}(pym.PyExc_TypeError))
        @ccall gc_safe = true $(pym.PyErr_SetString)(
            exc::PyObjectPtr, "query type arg must be integer"::Cstring
        )::Cvoid
        return nothing
    end
    return Int(ccall(pym.base.PyLong_AsLongLong, Clonglong, (PyObjectPtr,), arg))
end

# PORT: mod_swipl.c query_parms
"The list, frame, query, argument vector and keep flag of a query state; `nothing` with a Python `TypeError` set."
function query_parms(
    py::mod_swipl_module_api_t, args::PyObjectPtr
)::Union{Nothing, Tuple{PyObjectPtr, Int, Int, Int, Int}}
    pym = py.base
    exc = unsafe_load(Ptr{PyObjectPtr}(pym.PyExc_TypeError))
    msg = "Method expects a list [fid,qid,av,keep]"
    if ccall(pym.PyTuple_Size, Cssize_t, (PyObjectPtr,), args) != 1
        @ccall gc_safe = true $(pym.PyErr_SetString)(exc::PyObjectPtr, msg::Cstring)::Cvoid
        return nothing
    end

    tp = ccall(pym.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0)
    if !_py_type_has_flag(pym, tp, 25) ||
        ccall(py.PyList_Size, Cssize_t, (PyObjectPtr,), tp) != STATE_LIST_LENGTH
        @ccall gc_safe = true $(pym.PyErr_SetString)(exc::PyObjectPtr, msg::Cstring)::Cvoid
        return nothing
    end

    fid = Py_GetInt64Arg(py, 0, tp)
    fid === nothing && return nothing
    qid = Py_GetInt64Arg(py, 1, tp)
    qid === nothing && return nothing
    av = Py_GetInt64Arg(py, 2, tp)
    av === nothing && return nothing
    keep = Py_GetInt64Arg(py, 3, tp)
    keep === nothing && return nothing

    return (tp, fid, qid, av, keep)
end

# PORT: mod_swipl.c swipl_next_solution
# DIVERGES: difference 4. Pinned by test/library/test_s13swp5_swipy.jl (not run).
"`swipl.next_solution(state)`: the next answer of an open query, `False` when there is none."
function swipl_next_solution(
    py::mod_swipl_module_api_t, ldmain::PL_local_data{T}, self::PyObjectPtr,
    args::PyObjectPtr
)::PyObjectPtr where {T}
    done = false
    pym = py.base

    parms = query_parms(py, args)
    parms === nothing && return PyObjectPtr(C_NULL)
    tp, fid, qid, av, keep = parms
    qid == 0 && return ccall(pym.PyBool_FromLong, PyObjectPtr, (Clong,), 0)

    gd = _query_gd(ldmain)
    ld = GET_LD(gd)
    if ld === nothing
        Py_SetPrologErrorFromChars(pym, "swipl.next_solution(): not inner query")
        return PyObjectPtr(C_NULL)
    end

    save = ccall(pym.PyEval_SaveThread, Ptr{Cvoid}, ())         # Py_BEGIN_ALLOW_THREADS
    rc = PL_next_solution(gd, ld, qid)
    @ccall gc_safe = true $(pym.PyEval_RestoreThread)(save::Ptr{Cvoid})::Cvoid
    out = PyObjectPtr(C_NULL)

    if rc == PL_S_LAST || rc == PL_S_TRUE
        if rc == PL_S_LAST
            PL_cut_query(ld, qid)
            done = true
        end
        result = Ref{PyObjectPtr}(C_NULL)
        if !py_from_prolog(pym.base, ld, av + 2, result)
            ex = PL_exception(ld, 0)

            @assert ex != 0
            ex = PL_copy_term_ref(ld, ex)
            PL_clear_exception(ld)
            Py_SetPrologError(pym, ld, ex)
        end
        out = result[]
    elseif rc == PL_S_FALSE
        out = ccall(pym.PyBool_FromLong, PyObjectPtr, (Clong,), 0)
        PL_cut_query(ld, qid)
        done = true
    elseif rc == PL_S_EXCEPTION
        Py_SetPrologError(pym, ld, PL_exception(ld, qid))
        PL_cut_query(ld, qid)
        done = true
    elseif rc == PL_S_NOT_INNER
        Py_SetPrologErrorFromChars(pym, "swipl.next_solution(): not inner query")
        return PyObjectPtr(C_NULL)
    end
    if done
        if keep != 0
            PL_close_foreign_frame(ld, fid)
        else
            PL_discard_foreign_frame(ld, fid)
        end

        tuple_set_int(py, 1, tp, 0)                             # set qid to 0
        PL_thread_destroy_engine()
    end

    return out
end

# PORT: mod_swipl.c swipl_close_query
# DIVERGES: difference 4. Pinned by test/library/test_s13swp5_swipy.jl (not run).
"`swipl.close_query(state)`: cut an open query and drop or keep its bindings."
function swipl_close_query(
    py::mod_swipl_module_api_t, ldmain::PL_local_data{T}, self::PyObjectPtr,
    args::PyObjectPtr
)::PyObjectPtr where {T}
    pym = py.base

    parms = query_parms(py, args)
    parms === nothing && return PyObjectPtr(C_NULL)
    tp, fid, qid, av, keep = parms

    if qid != 0
        gd = _query_gd(ldmain)
        ld = GET_LD(gd)
        if ld === nothing || PL_cut_query(ld, qid) == PL_S_NOT_INNER
            Py_SetPrologErrorFromChars(pym, "swipl.next_solution(): not inner query")
            return PyObjectPtr(C_NULL)
        end
        if keep != 0
            PL_close_foreign_frame(ld, fid)
        else
            PL_discard_foreign_frame(ld, fid)
        end

        PL_thread_destroy_engine()
        tuple_set_int(py, 1, tp, 0)                             # set qid to 0
    end

    return _py_return_none(pym)
end

# PORT: mod_swipl.c swipl_engine
"`swipl.engine()`: the id of the attached Prolog engine, -1 when there is none."
function swipl_engine(
    py::mod_swipl_module_api_t, self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr
    tid = PL_thread_self()

    return ccall(py.base.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), tid)
end

# PORT: mod_swipl.c swipl_attach_engine
"`swipl.attach_engine()`: attach a Prolog engine to the calling thread; its id."
function swipl_attach_engine(
    py::mod_swipl_module_api_t, ldmain::PL_local_data{T}, self::PyObjectPtr,
    args::PyObjectPtr
)::PyObjectPtr where {T}
    tid = PL_thread_attach_engine(ldmain)
    tid >= 0 &&
        return ccall(py.base.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), tid)

    Py_SetPrologErrorFromChars(py.base, "Cannot create thread")
    return PyObjectPtr(C_NULL)
end

# PORT: mod_swipl.c swipl_detach_engine
"`swipl.detach_engine()`: drop one attachment of the calling thread's engine."
function swipl_detach_engine(
    py::mod_swipl_module_api_t, self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr
    PL_thread_destroy_engine() && return _py_return_none(py.base)

    Py_SetPrologErrorFromChars(py.base, "No thread to detach")
    return PyObjectPtr(C_NULL)
end

# PORT: mod_swipl.c swipl_erase
"`swipl.erase(ptr)`: erase the record `ptr` names."
function swipl_erase(
    py::mod_swipl_module_api_t, ld::PL_local_data{T}, self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr where {T}
    pym = py.base

    if ccall(pym.PyTuple_Size, Cssize_t, (PyObjectPtr,), args) == 1
        rec = ccall(                                            # borrowed ref
            pym.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0
        )
        rc = py_free_record(pym.base, ld, rec)
        rc != C_NULL && return rc
    end

    exc = unsafe_load(Ptr{PyObjectPtr}(pym.PyExc_TypeError))
    @ccall gc_safe = true $(pym.PyErr_SetString)(
        exc::PyObjectPtr, "swipl.erase(ptr) takes a record"::Cstring
    )::Cvoid
    return PyObjectPtr(C_NULL)
end

# ORIGINAL: difference 2; the database the entries serve and libpython's table, one per process as the interpreter is.
"What the `@cfunction` entries of `_swipl` work with."
mutable struct swipl_module_state_t
    api::Union{Nothing, mod_swipl_module_api_t}
    ldmain::Union{Nothing, AbstractLocalData}
end

# ORIGINAL: the one instance of the state.
const swipl_module_state = swipl_module_state_t(nothing, nothing)

# ORIGINAL: difference 6.
# The call is dynamic: the field has no term type, and inference would go through the whole kernel a second time without it.
"Run `f(api, ldmain)` for an entry of `_swipl`; `NULL` with a Python error set when it throws."
function _swipl_guard(f::F)::PyObjectPtr where {F}
    py = swipl_module_state.api::mod_swipl_module_api_t
    try
        return Base.invokelatest(
            f, py, swipl_module_state.ldmain::AbstractLocalData
        )::PyObjectPtr
    catch err
        text = Base.invokelatest(sprint, showerror, err)::String
        Py_SetPrologErrorFromChars(py.base, text)
        return PyObjectPtr(C_NULL)
    end
end

# ORIGINAL: difference 5.
"Call `f(ld)` with the engine of the calling task in the database of `ldmain`."
function _swipl_with_engine(
    f::F, py::mod_swipl_module_api_t, ldmain::PL_local_data{T}
)::PyObjectPtr where {F, T}
    ld = GET_LD(_query_gd(ldmain))
    if ld === nothing
        Py_SetPrologErrorFromChars(py.base, "No engine attached to this thread")
        return PyObjectPtr(C_NULL)
    end
    return f(ld)
end

# ORIGINAL: difference 7; the entry of `swipl.call`.
function _swipl_call_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_call(py.base, ldmain, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.cmd`.
function _swipl_cmd_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        _swipl_with_engine(ld -> swipl_cmd(py.base, ld, self, args), py, ldmain)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.apply_once`.
function _swipl_apply_once_entry(
    self::PyObjectPtr, args::PyObjectPtr, kwargs::PyObjectPtr
)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        _swipl_with_engine(
            ld -> swipl_apply_once(py.base, ld, self, args, kwargs), py, ldmain
        )
    end
end

# ORIGINAL: difference 7; the entry of `swipl.open_query`.
function _swipl_open_query_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_open_query(py, ldmain, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.next_solution`.
function _swipl_next_solution_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_next_solution(py, ldmain, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.close_query`.
function _swipl_close_query_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_close_query(py, ldmain, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.engine`.
function _swipl_engine_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_engine(py, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.attach_engine`.
function _swipl_attach_engine_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_attach_engine(py, ldmain, self, args)
    end
end

# ORIGINAL: difference 7; the entry of `swipl.detach_engine`.
function _swipl_detach_engine_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_detach_engine(py, self, args)
    end
end

# ORIGINAL: the part of `swipl_initialize` after `PL_initialise`, behind a function barrier on the term type.
"Register janus, load `library(janus)` and import `janus_swi.janus` into Python."
function _swipl_initialize_janus(
    py::mod_swipl_module_api_t, gd::PL_global_data{T}, ld::PL_local_data{T}
)::PyObjectPtr where {T}
    install_janus(gd, ld, PL_new_module(ld, mk_sym(T, :janus)))     # install_janus()
    rc = false
    pred = PL_predicate(ld, "use_module", 1, "user")
    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 1)
        rc =
            av != 0 &&
            PL_unify_termv(
                gd, ld, av + 0,
                (PL_FUNCTOR_CHARS, codeunits("library"), 1, PL_CHARS, codeunits("janus"))
            ) && PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pred, av)
        PL_discard_foreign_frame(ld, fid)
    end
    if rc
        t = PL_new_term_ref(ld)
        if !(
            t != 0 &&
            PL_put_term_from_chars(
                ld, t, UInt32(0), -1, codeunits("py_import('janus_swi.janus', [])")
            ) && PL_call(gd, ld, t, 0)
        )
            Py_SetPrologErrorFromChars(py.base, "import janus_swi as janus")   # and on to Py_RETURN_TRUE, as the C
        end
    else
        Py_SetPrologErrorFromChars(py.base, "Failed to load library(janus) into Prolog")
        return PyObjectPtr(C_NULL)
    end
    ccall(py.base.base.Py_IncRef, Cvoid, (PyObjectPtr,), py.base._Py_TrueStruct)
    return py.base._Py_TrueStruct
end

# PORT: mod_swipl.c swipl_initialize
# Differences 2 and 8. An argument that is no `str` fails the C's `assert(0)`; a `str` without a UTF-8 form leaves
# Python's own error and answers `NULL`.
"`_swipl.initialize(program, option ...)`: start Prolog, load `library(janus)` and import it as `janus`."
function swipl_initialize(
    py::mod_swipl_module_api_t, ldmain::Union{Nothing, AbstractLocalData},
    self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr
    argc = Int(ccall(py.base.PyTuple_Size, Cssize_t, (PyObjectPtr,), args))
    argv = String[]
    for i in 0:(argc - 1)
        a = ccall(
            py.base.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, i
        )
        if _py_unicode_check(py.base, a)
            p = ccall(
                py.base.base.PyUnicode_AsUTF8AndSize, Ptr{UInt8},
                (PyObjectPtr, Ptr{Cssize_t}), a, C_NULL
            )
            p == C_NULL && return PyObjectPtr(C_NULL)
            push!(argv, unsafe_string(p))
        else
            @assert false
        end
    end

    janus_statics.api = py.base.base                # what py_initialize_ would have set
    janus_statics.py_initialize_done = true
    local gd, ld, ok
    if ldmain === nothing
        gd, ld, ok = PL_initialise!(DefaultTerm, argv)
    else
        ld = ldmain
        gd = _query_gd(ld)
        ok = Base.invokelatest(PL_initialise!, gd, ld, argv)::Bool      # dynamic, as in `_swipl_guard`
    end
    if !ok
        Py_SetPrologErrorFromChars(py.base, "Failed to initialize SWI-Prolog")
        return PyObjectPtr(C_NULL)
    end
    swipl_module_state.api = py
    swipl_module_state.ldmain = ld
    return Base.invokelatest(_swipl_initialize_janus, py, gd, ld)::PyObjectPtr
end

# ORIGINAL: difference 7; the entry of `swipl.erase`.
function _swipl_erase_entry(self::PyObjectPtr, args::PyObjectPtr)::PyObjectPtr
    return _swipl_guard() do py, ldmain
        swipl_erase(py, ldmain, self, args)
    end
end

# ORIGINAL: CPython's `PyMethodDef`.
struct PyMethodDef_t
    ml_name::Cstring
    ml_meth::Ptr{Cvoid}
    ml_flags::Cint
    ml_doc::Cstring
end

# ORIGINAL: CPython's `PyModuleDef`, its `PyModuleDef_Base` written out.
struct PyModuleDef_t
    ob_refcnt::Csize_t
    ob_type::Ptr{Cvoid}
    m_init::Ptr{Cvoid}
    m_index::Cssize_t
    m_copy::Ptr{Cvoid}
    m_name::Cstring
    m_doc::Cstring
    m_size::Cssize_t
    m_methods::Ptr{PyMethodDef_t}
    m_slots::Ptr{Cvoid}
    m_traverse::Ptr{Cvoid}
    m_clear::Ptr{Cvoid}
    m_free::Ptr{Cvoid}
end

const METH_VARARGS = Cint(0x0001)           # ORIGINAL: CPython's methodobject.h
const METH_KEYWORDS = Cint(0x0002)          # ORIGINAL: CPython's methodobject.h
const PYTHON_API_VERSION = Cint(1013)       # ORIGINAL: CPython's modsupport.h

# PORT: mod_swipl.c swiplMethods
const swiplMethods = PyMethodDef_t[]
# PORT: mod_swipl.c swipl_module
const swipl_module = Ref{PyModuleDef_t}()

# ORIGINAL: one row of the method table; a literal name and doc string stay where they are.
function _py_method(
    name::String, meth::Ptr{Cvoid}, flags::Cint, doc::String
)::PyMethodDef_t
    return PyMethodDef_t(
        Base.unsafe_convert(Cstring, name), meth, flags,
        Base.unsafe_convert(Cstring, doc)
    )
end

# ORIGINAL: difference 7; the static initialisers of the method table and the module definition.
function _swipl_build_module_def()::Nothing
    isempty(swiplMethods) || return nothing
    push!(
        swiplMethods,
        _py_method(
            "call",
            @cfunction(_swipl_call_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)),
            METH_VARARGS, "Execute a Prolog query."
        ),
        _py_method(
            "cmd",
            @cfunction(_swipl_cmd_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)),
            METH_VARARGS,
            "Evaluate predicate as Boolean function.\n\nSynopsis: cmd(module, predicate, input ...) -> truth"
        ),
        _py_method(
            "apply_once",
            @cfunction(
                _swipl_apply_once_entry, PyObjectPtr,
                (PyObjectPtr, PyObjectPtr, PyObjectPtr)
            ),
            METH_VARARGS | METH_KEYWORDS,
            "Evaluate predicate as function.\n\nSynopsis: apply_once(module, predicate, input ...) -> output"
        ),
        _py_method(
            "open_query",
            @cfunction(_swipl_open_query_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)),
            METH_VARARGS, "Open a Prolog query."
        ),
        _py_method(
            "next_solution",
            @cfunction(
                _swipl_next_solution_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)
            ),
            METH_VARARGS, "Compute the next answer."
        ),
        _py_method(
            "close_query",
            @cfunction(
                _swipl_close_query_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)
            ),
            METH_VARARGS, "Close an open query."
        ),
        _py_method(
            "engine",
            @cfunction(_swipl_engine_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)),
            METH_VARARGS, "Return the engine id of the attached Prolog engine."
        ),
        _py_method(
            "attach_engine",
            @cfunction(
                _swipl_attach_engine_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)
            ),
            METH_VARARGS, "Attach a Prolog engine to the current thread."
        ),
        _py_method(
            "detach_engine",
            @cfunction(
                _swipl_detach_engine_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)
            ),
            METH_VARARGS, "Detach the engine from the current thread."
        ),
        _py_method(
            "erase",
            @cfunction(_swipl_erase_entry, PyObjectPtr, (PyObjectPtr, PyObjectPtr)),
            METH_VARARGS, "Erase a record."
        ),
        PyMethodDef_t(Cstring(C_NULL), C_NULL, 0, Cstring(C_NULL))     # Sentinel
    )
    swipl_module[] = PyModuleDef_t(
        typemax(UInt32), C_NULL, C_NULL, 0, C_NULL,             # PyModuleDef_HEAD_INIT
        Base.unsafe_convert(Cstring, "_swipl"),                 # name of module
        Base.unsafe_convert(Cstring, "Internal module providing access to SWI-Prolog."),
        -1,                                                     # state in global variables
        pointer(swiplMethods), C_NULL, C_NULL, C_NULL, C_NULL
    )
    return nothing
end

# PORT: mod_swipl.c PyInit__swipl
"The initialisation function of the Python module `_swipl`."
function PyInit__swipl()::PyObjectPtr
    janus_statics.py_module_initialize_done = true
    py = swipl_module_state.api::mod_swipl_module_api_t
    def = Base.unsafe_convert(Ptr{PyModuleDef_t}, swipl_module)
    return (@ccall gc_safe = true $(py.PyModule_Create2)( # PyModule_Create
        def::Ptr{PyModuleDef_t}, PYTHON_API_VERSION::Cint
    )::PyObjectPtr)
end

# ORIGINAL: difference 7.
"Set up `_swipl` for the database of `ldmain` and return `PyInit__swipl` for `PyImport_AppendInittab`."
function mod_swipl_module_inittab(
    py::mod_swipl_module_api_t, ldmain::PL_local_data{T}
)::Ptr{Cvoid} where {T}
    swipl_module_state.api = py
    swipl_module_state.ldmain = ldmain
    _swipl_build_module_def()
    return @cfunction(PyInit__swipl, PyObjectPtr, ())
end

#*******************************
#   THE LIBRARY (S13JANUS10)   *
#*******************************

# ORIGINAL: the look for libpython, which upstream's build links.
# DIVERGES: upstream's `janus` object cannot be opened without libpython; here the module is part of the kernel, so the
# library is looked for when the extension is installed, and its absence raises `shared_object(open, Msg)` naming it.
"Whether one of the libraries `names` loads; if not, raise `error(shared_object(open, Msg), _)`, `Msg` naming them."
function py_find_library(ld::PL_local_data{T}, names::Tuple)::Bool where {T}
    for name in names
        PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL) == C_NULL || return true
    end
    PL_shared_object_op_error(
        ld, :open,
        "library(janus) needs the system library $(join(names, ", ")): $(PL_dlerror())"
    )
    return false
end

# ORIGINAL: the entry of `static_extensions` for `janus`: nothing is registered when libpython is missing.
"Install `library(janus)`'s foreign predicates in `m` when libpython loads."
function install_janus_library(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    py_find_library(ld, PY_LIBRARIES) || return nothing
    install_janus(gd, ld, m)
    return nothing
end
