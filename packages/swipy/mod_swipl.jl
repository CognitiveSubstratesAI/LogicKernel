# UPSTREAM: swipl-devel packages/swipy/janus/mod_swipl.c @ 96e02ac79f99
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2025, SWI-Prolog Solutions b.v.
#
# S13JANUS8, piece P8: the calls from Python into Prolog, `swipl.call`, `swipl.apply_once` and `swipl.cmd`
# (mod_swipl.c lines 1-423). `py_unify`, `py_from_prolog` and
# `py_record`, which this piece calls, are written by the other pieces.
#
# The differences from upstream, cited by number below (janus.jl's differences hold here too):
# (1) the functions of libpython this piece calls are in its own table, `mod_swipl_api_t`, which holds janus.jl's.
# (2) the engine is an argument: a caller from Python gives the local data of the database it serves, and the thread
#     attached to that database runs the query.
# (3) the C's static predicate `py_call_string/3` and static module `user` belong to one database, so they are looked
#     up at each call.
# (4) DIVERGES: there is no `PL_unregister_atom` of the module and predicate names: `PL_new_atom_wchars` gives the reference
#     of its lookup back itself (`_atom_word!`, src/pl-inline.jl). Pinned by the testset "the name atoms of swipl.call hold
#     no reference" of test/library/test_s13janus11_wb.jl (not run).

# No upstream twin: difference 1.
"The functions and objects of libpython the calls from Python into Prolog use."
struct mod_swipl_api_t
    base::py_api_t
    PyImport_Import::Ptr{Cvoid}
    PyObject_CallObject::Ptr{Cvoid}
    PyErr_SetObject::Ptr{Cvoid}
    PyErr_SetString::Ptr{Cvoid}
    PyTuple_New::Ptr{Cvoid}
    PyTuple_SetItem::Ptr{Cvoid}
    PyTuple_Size::Ptr{Cvoid}
    PyTuple_GetItem::Ptr{Cvoid}
    PyLong_FromLongLong::Ptr{Cvoid}
    PyLong_AsLong::Ptr{Cvoid}
    PyBool_FromLong::Ptr{Cvoid}
    PyType_GetFlags::Ptr{Cvoid}
    PyArg_ParseTupleAndKeywords::Ptr{Cvoid}
    PyUnicode_AsWideCharString::Ptr{Cvoid}
    PyMem_Free::Ptr{Cvoid}
    PyEval_SaveThread::Ptr{Cvoid}
    PyEval_RestoreThread::Ptr{Cvoid}
    PyExc_KeyboardInterrupt::Ptr{Cvoid}     # address of the `PyObject *` variable
    PyExc_SystemExit::Ptr{Cvoid}            # address of the `PyObject *` variable
    PyExc_TypeError::Ptr{Cvoid}             # address of the `PyObject *` variable
    PyBool_Type::Ptr{Cvoid}                 # the object itself, as the three below
    _Py_NoneStruct::Ptr{Cvoid}
    _Py_TrueStruct::Ptr{Cvoid}
    _Py_FalseStruct::Ptr{Cvoid}
end

# ORIGINAL: difference 1.
"Look up `mod_swipl_api_t`'s symbols; `nothing` when libpython or one of the symbols is missing."
function mod_swipl_load_api()::Union{Nothing, mod_swipl_api_t}
    base = py_load_api()
    base === nothing && return nothing
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL && continue
        symbols = fieldnames(mod_swipl_api_t)[2:end]
        addresses = map(s -> PL_dlsym(handle, String(s)), symbols)
        any(==(C_NULL), addresses) && return nothing
        return mod_swipl_api_t(base, addresses...)
    end
    return nothing
end

# ORIGINAL: C's `Py_TYPE` macro, the word after the reference count (64-bit, not the free-threaded build).
"The type object of `o`."
_py_type(o::PyObjectPtr)::PyObjectPtr = unsafe_load(Ptr{PyObjectPtr}(o), 2)

# ORIGINAL: C's `PyUnicode_Check` macro (`Py_TPFLAGS_UNICODE_SUBCLASS`).
"Is `o` a Python `str` or an instance of a subclass?"
function _py_unicode_check(py::mod_swipl_api_t, o::PyObjectPtr)::Bool
    flags = ccall(py.PyType_GetFlags, Culong, (PyObjectPtr,), _py_type(o))
    return flags & (Culong(1) << 28) != 0
end

# ORIGINAL: C's `static PyObject *` caches of `mod_janus` and `swipl_apply_once`; one interpreter per process.
const mod_janus_cache = Ref{PyObjectPtr}(C_NULL)
# ORIGINAL: the empty tuple `swipl_apply_once` parses its keyword arguments with.
const swipl_apply_once_empty = Ref{PyObjectPtr}(C_NULL)

# PORT: mod_swipl.c mod_janus
function mod_janus(py::mod_swipl_api_t)::PyObjectPtr
    if mod_janus_cache[] == C_NULL
        janus_name = ccall(
            py.base.PyUnicode_FromString, PyObjectPtr, (Cstring,), "janus_swi"
        )
        if janus_name != C_NULL
            mod_janus_cache[] = @ccall gc_safe = true $(py.PyImport_Import)(
                janus_name::PyObjectPtr
            )::PyObjectPtr
        end
        @ccall gc_safe = true $(py.base.Py_DecRef)(janus_name::PyObjectPtr)::Cvoid
    end
    return mod_janus_cache[]
end

# PORT: mod_swipl.c Py_SetPrologErrorFromObject
"Raise `janus_swi.PrologError(obj)` in Python."
function Py_SetPrologErrorFromObject(py::mod_swipl_api_t, obj::PyObjectPtr)::Nothing
    constructor = PyObjectPtr(C_NULL)
    argv = PyObjectPtr(C_NULL)
    janus = mod_janus(py)
    if janus != C_NULL
        constructor = @ccall gc_safe = true $(py.base.PyObject_GetAttrString)(
            janus::PyObjectPtr, "PrologError"::Cstring
        )::PyObjectPtr
        if constructor != C_NULL
            argv = @ccall gc_safe = true $(py.PyTuple_New)(1::Cssize_t)::PyObjectPtr
        end
    end
    if argv != C_NULL
        ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), obj)
        ccall(
            py.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr), argv, 0, obj
        )
        ex = @ccall gc_safe = true $(py.PyObject_CallObject)(
            constructor::PyObjectPtr, argv::PyObjectPtr
        )::PyObjectPtr
        if ex != C_NULL
            @ccall gc_safe = true $(py.PyErr_SetObject)(
                constructor::PyObjectPtr, ex::PyObjectPtr
            )::Cvoid
            @ccall gc_safe = true $(py.base.Py_DecRef)(ex::PyObjectPtr)::Cvoid
        end
    end
    @ccall gc_safe = true $(py.base.Py_DecRef)(constructor::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(py.base.Py_DecRef)(argv::PyObjectPtr)::Cvoid
    return nothing
end

# PORT: mod_swipl.c is_unwind_exception
"The argument of `unwind(A)`, else 0."
function is_unwind_exception(ld::PL_local_data{T}, ex::term_t)::term_t where {T}
    if PL_is_functor(ld, ex, mk_sym(T, :unwind), 1)
        a = PL_new_term_ref(ld)
        if a != 0 && PL_get_arg(ld, 1, ex, a)
            return a
        end
    end
    return 0
end

# PORT: mod_swipl.c is_halt_exception
"The status of `halt(Status)`, else `nothing`."
function is_halt_exception(ld::PL_local_data{T}, a::term_t)::Union{Nothing, Int} where {T}
    if PL_is_functor(ld, a, mk_sym(T, :halt), 1) && PL_get_arg(ld, 1, a, a)
        return PL_get_integer(ld, a)
    end
    return nothing
end

# PORT: mod_swipl.c Py_SetPrologError
"Raise the Python exception that stands for the Prolog exception `ex`."
function Py_SetPrologError(
    py::mod_swipl_api_t, ld::PL_local_data{T}, ex::term_t
)::Nothing where {T}
    code::Union{Nothing, Int} = nothing
    exa = is_unwind_exception(ld, ex)
    if exa != 0
        a = PL_get_atom(ld, exa)
        if a !== nothing && _sym_is(a, :keyboard_interrupt)
            exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_KeyboardInterrupt))
            @ccall gc_safe = true $(py.PyErr_SetObject)(
                exc::PyObjectPtr, C_NULL::PyObjectPtr
            )::Cvoid
            return nothing
        end
        code = is_halt_exception(ld, exa)
    end
    if code !== nothing
        exit_code = ccall(py.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), code)
        exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_SystemExit))
        @ccall gc_safe = true $(py.PyErr_SetObject)(
            exc::PyObjectPtr, exit_code::PyObjectPtr
        )::Cvoid
    else
        obj = py_record(py.base, ld, ex)
        Py_SetPrologErrorFromObject(py, obj)
        @ccall gc_safe = true $(py.base.Py_DecRef)(obj::PyObjectPtr)::Cvoid
    end
    return nothing
end

# PORT: mod_swipl.c Py_SetPrologErrorFromChars
function Py_SetPrologErrorFromChars(py::mod_swipl_api_t, s::String)::Nothing
    msg = ccall(py.base.PyUnicode_FromString, PyObjectPtr, (Cstring,), s)
    Py_SetPrologErrorFromObject(py, msg)
    @ccall gc_safe = true $(py.base.Py_DecRef)(msg::PyObjectPtr)::Cvoid
    return nothing
end

# PORT: mod_swipl.c unify_input
"Unify `t` with the input bindings of `swipl.call`: the second argument, or an empty dict."
function unify_input(
    py::mod_swipl_api_t, ld::PL_local_data{T}, t::term_t, arity::Int, args::PyObjectPtr
)::Bool where {T}
    if arity == 1                                   # no input arguments
        return PL_put_dict(ld, t, mk_sym(T, :py), 0, T[], 0)
    else
        arg = ccall(
            py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 1
        )
        return py_unify(py.base, ld, t, arg, UInt16(0))
    end
end

# PORT: mod_swipl.c keep_bindings
"Is the third argument of `swipl.call` the Python `True`?"
function keep_bindings(py::mod_swipl_api_t, args::PyObjectPtr)::Bool
    ccall(py.PyTuple_Size, Cssize_t, (PyObjectPtr,), args) >= 3 || return false
    kp = ccall(py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 2)
    return kp != C_NULL && _py_type(kp) == py.PyBool_Type &&
           ccall(py.PyLong_AsLong, Clong, (PyObjectPtr,), kp) != 0
end

# PORT: mod_swipl.c swipl_call
"`swipl.call(query, bindings, keep)`: run `janus:py_call_string/3` once."
function swipl_call(
    py::mod_swipl_api_t, ldmain::PL_local_data{T}, self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr where {T}
    out = PyObjectPtr(C_NULL)
    arity = Int(ccall(py.PyTuple_Size, Cssize_t, (PyObjectPtr,), args))

    if janus_statics.py_finalizing
        ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), py._Py_NoneStruct)
        return py._Py_NoneStruct                    # error?
    end

    if arity == 0 || arity > 3
        exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_TypeError))
        @ccall gc_safe = true $(py.PyErr_SetString)(
            exc::PyObjectPtr,
            "swipl.call(query,bindings,keep) takes 1..3 arguments"::Cstring
        )::Cvoid
        return PyObjectPtr(C_NULL)
    end

    if PL_thread_attach_engine(ldmain) == -1
        Py_SetPrologErrorFromChars(py, "Cannot create thread")
        return PyObjectPtr(C_NULL)
    end
    gd = _query_gd(ldmain)
    ld = GET_LD(gd)::PL_local_data{T}               # difference 2

    pred = PL_predicate(ld, "py_call_string", 3, "janus")   # difference 3
    user = PL_new_module(ld, mk_sym(T, :user))

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 3)

        query = ccall(
            py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0
        )
        if py_unify(py.base, ld, av + 0, query, UInt16(0)) &&
            unify_input(py, ld, av + 1, arity, args)
            qid = PL_open_query(
                gd, ld, user, PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS, pred, av
            )
            save = ccall(py.PyEval_SaveThread, Ptr{Cvoid}, ())      # Py_BEGIN_ALLOW_THREADS
            rc = PL_next_solution(gd, ld, qid)
            @ccall gc_safe = true $(py.PyEval_RestoreThread)(save::Ptr{Cvoid})::Cvoid
            if rc == PL_S_TRUE || rc == PL_S_LAST
                result = Ref{PyObjectPtr}(C_NULL)
                if !py_from_prolog(py.base, ld, av + 2, result)
                    ex = PL_exception(ld, 0)

                    @assert ex != 0
                    ex = PL_copy_term_ref(ld, ex)
                    PL_clear_exception(ld)
                    Py_SetPrologError(py, ld, ex)
                end
                out = result[]
            elseif rc == PL_S_FALSE
                out = ccall(py.PyBool_FromLong, PyObjectPtr, (Clong,), 0)
            elseif rc == PL_S_EXCEPTION
                Py_SetPrologError(py, ld, PL_exception(ld, qid))
            end
            PL_cut_query(ld, qid)
        end

        if keep_bindings(py, args)
            PL_close_foreign_frame(ld, fid)
        else
            PL_discard_foreign_frame(ld, fid)
        end
    end

    PL_thread_destroy_engine()

    return out
end

# PORT: mod_swipl.c py_obj_to_atom
"The atom with the text of the Python string `obj`; `nothing` with a Python error set, `ex` its text for a non-string."
function py_obj_to_atom(
    py::mod_swipl_api_t, ld::PL_local_data{T}, obj::PyObjectPtr, ex::String
)::Union{Nothing, T} where {T}
    if _py_unicode_check(py, obj)
        len = Ref{Cssize_t}(0)

        s = ccall(
            py.PyUnicode_AsWideCharString, Ptr{Cwchar_t}, (PyObjectPtr, Ref{Cssize_t}),
            obj, len
        )
        check_error(py.base, ld, PyObjectPtr(s)) == C_NULL && return nothing

        text = UInt32[reinterpret(UInt32, unsafe_load(s, i)) for i in 1:len[]]
        a = PL_new_atom_wchars(ld, Int(len[]), text)
        ccall(py.PyMem_Free, Cvoid, (Ptr{Cvoid},), s)

        return a
    end

    exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_TypeError))
    @ccall gc_safe = true $(py.PyErr_SetString)(exc::PyObjectPtr, ex::Cstring)::Cvoid
    return nothing
end

# PORT: mod_swipl.c swipl_apply_once
# DIVERGES: difference 4.
"`swipl.apply_once(module, predicate, input ..., fail=obj)`: one solution, the last argument the output."
function swipl_apply_once(
    py::mod_swipl_api_t, ld::PL_local_data{T}, self::PyObjectPtr, args::PyObjectPtr,
    kwargs::PyObjectPtr
)::PyObjectPtr where {T}
    argc = Int(ccall(py.PyTuple_Size, Cssize_t, (PyObjectPtr,), args))
    rc = PyObjectPtr(C_NULL)
    mname::Union{Nothing, T} = nothing
    pname::Union{Nothing, T} = nothing
    gd = _query_gd(ld)

    if argc >= 2
        on_fail = Ref{PyObjectPtr}(C_NULL)

        if kwargs != C_NULL
            keyword = UInt8[0x66, 0x61, 0x69, 0x6c, 0x00]           # "fail"
            if swipl_apply_once_empty[] == C_NULL
                swipl_apply_once_empty[] = @ccall gc_safe = true $(py.PyTuple_New)(
                    0::Cssize_t
                )::PyObjectPtr
                swipl_apply_once_empty[] == C_NULL && return PyObjectPtr(C_NULL)
            end
            parsed = GC.@preserve keyword begin
                kwds = Ptr{UInt8}[pointer(keyword), Ptr{UInt8}(C_NULL)]
                @ccall gc_safe = true $(py.PyArg_ParseTupleAndKeywords)(
                    swipl_apply_once_empty[]::PyObjectPtr,
                    kwargs::PyObjectPtr,
                    "|\$O"::Cstring,
                    kwds::Ptr{Ptr{UInt8}};
                    on_fail::Ref{PyObjectPtr}       # the variadic part
                )::Cint
            end
            parsed == 0 && return PyObjectPtr(C_NULL)
        end

        obj = ccall(py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0)
        mname = py_obj_to_atom(py, ld, obj, "module expected")
        mname === nothing && @goto error
        obj = ccall(py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 1)
        pname = py_obj_to_atom(py, ld, obj, "predicate name expected")
        pname === nothing && @goto error

        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, argc - 1)
            if av != 0
                for i in 2:(argc - 1)
                    obj = ccall(
                        py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, i
                    )
                    py_unify(py.base, ld, av + i - 2, obj, UInt16(0)) || @goto eunify
                end
            end

            m = PL_new_module(ld, mname)
            f = PL_new_functor(ld, pname, argc - 1)
            pred = PL_pred(ld, f, m)

            qid = PL_open_query(
                gd, ld, m, PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS, pred, av
            )
            if qid != 0
                save = ccall(py.PyEval_SaveThread, Ptr{Cvoid}, ())  # Py_BEGIN_ALLOW_THREADS
                r = PL_next_solution(gd, ld, qid)
                @ccall gc_safe = true $(py.PyEval_RestoreThread)(save::Ptr{Cvoid})::Cvoid
                if r == PL_S_TRUE || r == PL_S_LAST
                    PL_cut_query(ld, qid)
                    result = Ref{PyObjectPtr}(C_NULL)
                    if !py_from_prolog(py.base, ld, av + argc - 2, result)
                        Py_SetPrologError(py, ld, PL_exception(ld, 0))
                    end
                    rc = result[]
                elseif r == PL_S_EXCEPTION
                    Py_SetPrologError(py, ld, PL_exception(ld, qid))
                    PL_cut_query(ld, qid)
                elseif r == PL_S_FALSE
                    PL_cut_query(ld, qid)
                    if on_fail[] != C_NULL
                        rc = on_fail[]
                        ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), rc)
                    else
                        Py_SetPrologErrorFromChars(py, "apply_once(): goal failed")
                    end
                else
                    @assert false
                end
            end
            @label eunify
            PL_discard_foreign_frame(ld, fid)
        end
    else
        exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_TypeError))
        @ccall gc_safe = true $(py.PyErr_SetString)(
            exc::PyObjectPtr,
            "swipl.apply_once(module, predicate, [input ...]) expected"::Cstring
        )::Cvoid
    end

    @label error
    return rc
end

# PORT: mod_swipl.c swipl_cmd
# DIVERGES: difference 4.
"`swipl.cmd(module, predicate, arg ...)`: prove the goal once and answer `True`, `False` or `undefined`."
function swipl_cmd(
    py::mod_swipl_api_t, ld::PL_local_data{T}, self::PyObjectPtr, args::PyObjectPtr
)::PyObjectPtr where {T}
    argc = Int(ccall(py.PyTuple_Size, Cssize_t, (PyObjectPtr,), args))
    rc = PyObjectPtr(C_NULL)
    mname::Union{Nothing, T} = nothing
    pname::Union{Nothing, T} = nothing
    gd = _query_gd(ld)

    if argc >= 2
        arity = argc - 2

        obj = ccall(py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 0)
        mname = py_obj_to_atom(py, ld, obj, "module expected")
        mname === nothing && @goto error
        obj = ccall(py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args, 1)
        pname = py_obj_to_atom(py, ld, obj, "predicate name expected")
        pname === nothing && @goto error

        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, arity)
            if av != 0
                for i in 0:(arity - 1)
                    obj = ccall(
                        py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), args,
                        i + 2
                    )
                    py_unify(py.base, ld, av + i, obj, UInt16(0)) || @goto eunify
                end
            end

            m = PL_new_module(ld, mname)
            f = PL_new_functor(ld, pname, arity)
            pred = PL_pred(ld, f, m)

            qid = PL_open_query(
                gd, ld, m, PL_Q_CATCH_EXCEPTION | PL_Q_EXT_STATUS, pred, av
            )
            if qid != 0
                save = ccall(py.PyEval_SaveThread, Ptr{Cvoid}, ())  # Py_BEGIN_ALLOW_THREADS
                r = PL_next_solution(gd, ld, qid)
                @ccall gc_safe = true $(py.PyEval_RestoreThread)(save::Ptr{Cvoid})::Cvoid
                if r == PL_S_TRUE || r == PL_S_LAST
                    PL_cut_query(ld, qid)
                    if PL_get_delay_list(ld, 0)
                        rc = @ccall gc_safe = true $(py.base.PyObject_GetAttrString)(
                            mod_janus(py)::PyObjectPtr, "undefined"::Cstring
                        )::PyObjectPtr
                    else
                        rc = py._Py_TrueStruct
                    end
                    ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), rc)
                elseif r == PL_S_EXCEPTION
                    Py_SetPrologError(py, ld, PL_exception(ld, qid))
                    PL_cut_query(ld, qid)
                elseif r == PL_S_FALSE
                    PL_cut_query(ld, qid)
                    rc = py._Py_FalseStruct
                    ccall(py.base.Py_IncRef, Cvoid, (PyObjectPtr,), rc)
                else
                    @assert false
                end
            end
            @label eunify
            PL_discard_foreign_frame(ld, fid)
        end
    else
        exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_TypeError))
        @ccall gc_safe = true $(py.PyErr_SetString)(
            exc::PyObjectPtr, "swipl.cmd(module, predicate, [arg ...]) expected"::Cstring
        )::Cvoid
    end

    @label error
    return rc
end
