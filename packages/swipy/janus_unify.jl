# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ 96e02ac79f99
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS2: the conversion of a Python object into a Prolog term (janus.c lines 609-1127). Included after janus.jl.
# py_is_record and py_unify_record are in janus_init.jl.
#
# The differences from upstream besides those of janus.jl, cited by number below:
# (5) a C static inside a function, or for one function, is a `Ref` const.
# (6) there is no `PL_STRINGS_MARK`: the text handed to `PL_unify_chars` is a copy owned by Julia.
# (7) the arrays `fast`/`pl_keys` of a dict are one `Vector` of key terms. A key term holds no counted atom
#     reference, so `_PL_unregister_keys` (pl-fli.jl, which takes atom words) has nothing to release and is not called.
# (8) the macros `Py*_Check` of Python.h are written here as the type tests they make.

# No upstream twin: difference 8; the flag bits of Python.h's Py_TPFLAGS_*_SUBCLASS.
const _UNIFY_TPFLAGS_LONG = Culong(1) << 24
# ORIGINAL: difference 8.
const _UNIFY_TPFLAGS_TUPLE = Culong(1) << 26
# ORIGINAL: difference 8.
const _UNIFY_TPFLAGS_UNICODE = Culong(1) << 28
# ORIGINAL: difference 8.
const _UNIFY_TPFLAGS_DICT = Culong(1) << 29

# ORIGINAL: difference 8; C's `Py_TYPE(o)`, the word after the reference count (not the free-threaded build).
"The type object of `obj`."
_unify_type_of(obj::PyObjectPtr)::PyObjectPtr =
    unsafe_load(Ptr{PyObjectPtr}(obj + sizeof(Ptr{Cvoid})))

# ORIGINAL: difference 8; `PyType_FastSubclass`.
"Whether the type of `obj` has the flag `flag`."
function _unify_has_flag(py::py_api_t, obj::PyObjectPtr, flag::Culong)::Bool
    flags = ccall(py.PyType_GetFlags, Culong, (PyObjectPtr,), _unify_type_of(obj))
    return (flags & flag) != 0
end

# ORIGINAL: difference 8; `PyObject_TypeCheck`.
"Whether `obj` is an instance of `type` or of a subtype of it."
function _unify_is_a(py::py_api_t, obj::PyObjectPtr, type::PyObjectPtr)::Bool
    tp = _unify_type_of(obj)
    tp == type && return true
    return ccall(py.PyType_IsSubtype, Cint, (PyObjectPtr, PyObjectPtr), tp, type) != 0
end

# ORIGINAL: C's `Py_DECREF`/`Py_CLEAR` with the GIL held; NULL-safe.
"Drop a reference to `o`."
function _unify_decref(py::py_api_t, o::PyObjectPtr)::Nothing
    @ccall gc_safe = true $(py.Py_DecRef)(o::PyObjectPtr)::Cvoid
    return nothing
end

# ORIGINAL: the import of one attribute of a module, as PyEnum_Check and func_Fraction write it out.
"A new reference to `module.attribute`; `C_NULL` with a Prolog exception when that fails."
function _unify_import_attr(
    py::py_api_t, ld::PL_local_data{T}, mod_text::String, attribute::String
)::PyObjectPtr where {T}
    result = PyObjectPtr(C_NULL)
    mod = PyObjectPtr(C_NULL)
    mod_name = check_error(
        py, ld, ccall(py.PyUnicode_FromString, PyObjectPtr, (Cstring,), mod_text)
    )
    if mod_name != C_NULL
        mod = check_error(
            py, ld,
            (@ccall gc_safe = true $(py.PyImport_Import)(
                mod_name::PyObjectPtr
            )::PyObjectPtr)
        )
        if mod != C_NULL
            result = check_error(
                py,
                ld,
                @ccall gc_safe = true $(py.PyObject_GetAttrString)(
                    mod::PyObjectPtr, attribute::Cstring
                )::PyObjectPtr
            )
        end
    end
    _unify_decref(py, mod_name)
    _unify_decref(py, mod)
    return result
end

# PORT: janus.c enum_constructor
const enum_constructor = Ref{PyObjectPtr}(C_NULL)

# PORT: janus.c PyEnum_Check
"Whether `obj` is an instance of `enum.Enum` (not 0; -1 is Python's error)."
function PyEnum_Check(py::py_api_t, ld::PL_local_data{T}, obj::PyObjectPtr)::Cint where {T}
    if enum_constructor[] == C_NULL
        enum_constructor[] = _unify_import_attr(py, ld, "enum", "Enum")
    end
    return (@ccall gc_safe = true $(py.PyObject_IsInstance)(
        obj::PyObjectPtr, enum_constructor[]::PyObjectPtr
    )::Cint)
end

# PORT: janus.c py_unify_enum
"Unify `t` with the name of the enum member `obj`."
function py_unify_enum(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr
)::Bool where {T}
    name = @ccall gc_safe = true $(py.PyObject_GetAttrString)(
        obj::PyObjectPtr, "name"::Cstring
    )::PyObjectPtr
    return py_unify_unicode(py, ld, t, name, UInt16(0))
end

# ORIGINAL: difference 5; the static `func` of func_Fraction.
const _func_Fraction_cache = Ref{PyObjectPtr}(C_NULL)

# PORT: janus.c func_Fraction
"The `fractions.Fraction` constructor."
function func_Fraction(py::py_api_t, ld::PL_local_data{T})::PyObjectPtr where {T}
    if _func_Fraction_cache[] == C_NULL
        _func_Fraction_cache[] = _unify_import_attr(py, ld, "fractions", "Fraction")
    end
    return _func_Fraction_cache[]
end

# PORT: janus.c py_unify_fraction
# `str()` of a Fraction is `N/D` or `N`; the `/` is made the `r` of a Prolog rational.
"Unify `t` with the rational number of the Python fraction `obj`."
function py_unify_fraction(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr
)::Bool where {T}
    str = check_error(
        py, ld, (@ccall gc_safe = true $(py.PyObject_Str)(obj::PyObjectPtr)::PyObjectPtr)
    )
    str == C_NULL && return false

    rc = true
    len = Ref{Cssize_t}(0)
    s = ccall(
        py.PyUnicode_AsUTF8AndSize, Ptr{UInt8}, (PyObjectPtr, Ref{Cssize_t}), str, len
    )
    if s != C_NULL
        s2 = copy(unsafe_wrap(Vector{UInt8}, s, Int(len[])))
        rc2 = true
        sep = findfirst(==(UInt8('/')), s2)
        sep === nothing || (s2[sep] = UInt8('r'))
        tmp = PL_new_term_ref(ld)
        rc =
            tmp != 0 &&
            PL_put_term_from_chars(
                ld, tmp, UInt32(REP_UTF8 | CVT_EXCEPTION), Int(len[]), s2
            )
        if rc
            rc2 = PL_is_rational(ld, tmp)
            rc = rc2 && PL_unify(ld, t, tmp)
        end

        tmp != 0 && PL_reset_term_refs(ld, tmp)
        rc2 || (rc = PL_type_error(ld, "rational", tmp))
    else
        rc = check_error(py, ld, PyObjectPtr(C_NULL)) != C_NULL
    end
    _unify_decref(py, str)
    return rc
end

# ORIGINAL: difference 5; the static `hex` of py_unify_long.
const _py_hex_cache = Ref{PyObjectPtr}(C_NULL)

# PORT: janus.c py_unify_long
# An integer beyond 64 bits is passed as the text `hex()` makes of it.
"Unify `t` with the Python integer `obj`."
function py_unify_long(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr
)::Bool where {T}
    overflow = Ref{Cint}(0)
    v = ccall(
        py.PyLong_AsLongLongAndOverflow, Clonglong, (PyObjectPtr, Ref{Cint}), obj, overflow
    )
    overflow[] == 0 && return PL_unify_int64(ld, t, Int(v))

    rc = false
    if _py_hex_cache[] == C_NULL
        builtins = ccall(py.PyEval_GetBuiltins, PyObjectPtr, ())    # borrowed
        _py_hex_cache[] = @ccall gc_safe = true $(py.PyDict_GetItemString)(
            builtins::PyObjectPtr, "hex"::Cstring
        )::PyObjectPtr
        if _py_hex_cache[] == C_NULL
            ex = PL_new_term_ref(ld)
            return ex != 0 &&
                   PL_put_atom_chars(ld, ex, codeunits("hex")) &&
                   PL_existence_error(ld, "python_builtin", ex)
        end
    end

    av = @ccall gc_safe = true $(py.PyTuple_New)(1::Cssize_t)::PyObjectPtr
    if av != C_NULL
        ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), obj)
        ccall(py.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr), av, 0, obj)
        hobj = check_error(
            py,
            ld,
            @ccall gc_safe = true $(py.PyObject_CallObject)(
                _py_hex_cache[]::PyObjectPtr, av::PyObjectPtr
            )::PyObjectPtr
        )
        _unify_decref(py, av)
        if hobj != C_NULL
            len = Ref{Cssize_t}(0)
            s = ccall(
                py.PyUnicode_AsUTF8AndSize, Ptr{UInt8}, (PyObjectPtr, Ref{Cssize_t}),
                hobj, len
            )
            text = copy(unsafe_wrap(Vector{UInt8}, s, Int(len[])))
            tmp = PL_new_term_ref(ld)
            rc =
                tmp != 0 &&
                PL_put_term_from_chars(ld, tmp, UInt32(REP_UTF8), length(text), text) &&
                PL_unify(ld, t, tmp)
            _unify_decref(py, hobj)
        end
    end

    return rc
end

# PORT: janus.c py_unify_unicode
"Unify `t` with the text of the Python string `obj`, as the `PYU_SMASK` bits of `flags` say."
function py_unify_unicode(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    rc = true
    tflags = (PL_ATOM, PL_STRING, PL_CODE_LIST, PL_CHAR_LIST)
    uflags = Int(REP_UTF8) | tflags[Int(flags & PYU_SMASK) + 1]

    len = Ref{Cssize_t}(0)
    s = ccall(
        py.PyUnicode_AsUTF8AndSize, Ptr{UInt8}, (PyObjectPtr, Ref{Cssize_t}), obj, len
    )
    check_error(py, ld, PyObjectPtr(s)) == C_NULL && return false
    text = copy(unsafe_wrap(Vector{UInt8}, s, Int(len[])))      # difference 6
    a = term_t(0)
    if (flags & PYU_CODES) != 0                                 # codes or chars
        a = PL_new_term_ref(ld)
        rc =
            a != 0 &&
            PL_unify_functor(ld, t, mk_sym(T, :string), 1) &&
            PL_get_arg(ld, 1, t, a)
        rc && (t = a)
    end
    rc = rc && PL_unify_chars(ld, t, uflags, length(text), text)
    a != 0 && PL_reset_term_refs(ld, a)
    return rc
end

# PORT: janus.c py_unify_tuple
"Unify `t` with the compound `-(A1, ...)` of the Python tuple `obj`."
function py_unify_tuple(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    arity = Int(ccall(py.PyTuple_Size, Cssize_t, (PyObjectPtr,), obj))
    if PL_unify_compound(ld, t, PL_new_functor(ld, mk_sym(T, :-), arity))
        a = PL_new_term_ref(ld)
        a == 0 && return false
        for i in 0:(arity - 1)
            py_a = ccall(
                py.PyTuple_GetItem, PyObjectPtr, (PyObjectPtr, Cssize_t), obj, i
            )
            _PL_get_arg(ld, i + 1, t, a)
            py_unify(py, ld, a, py_a, flags) || return false
        end
        PL_reset_term_refs(ld, a)
        return true
    end
    return false
end

# PORT: janus.c py_unify_sequence
"Unify `t` with the list of the items of the Python sequence `obj`."
function py_unify_sequence(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    len = Int((@ccall gc_safe = true $(py.PySequence_Size)(obj::PyObjectPtr)::Cssize_t))
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)

    (tail == 0 || head == 0) && return false
    for i in 0:(len - 1)
        el = @ccall gc_safe = true $(py.PySequence_GetItem)(
            obj::PyObjectPtr, i::Cssize_t
        )::PyObjectPtr
        el == C_NULL && return false
        rc = PL_unify_list(ld, tail, head, tail) && py_unify(py, ld, head, el, flags)
        _unify_decref(py, el)
        rc || return false
    end

    return PL_unify_nil(ld, tail)
end

# PORT: janus.c py_unify_iter
"Unify `t` with the list of what the Python iterator `obj` yields."
function py_unify_iter(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    tail = PL_copy_term_ref(ld, t)
    head = PL_new_term_ref(ld)

    (tail == 0 || head == 0) && return false
    while true
        item = @ccall gc_safe = true $(py.PyIter_Next)(obj::PyObjectPtr)::PyObjectPtr
        item == C_NULL && break
        rc = PL_unify_list(ld, tail, head, tail) && py_unify(py, ld, head, item, flags)
        _unify_decref(py, item)
        rc || return false
    end

    return PL_exception(ld, 0) == 0 && PL_unify_nil(ld, tail)
end

# PORT: janus.c py_unify_set
"Unify `t` with `py_set(List)` of the Python set `obj`."
function py_unify_set(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    iter = @ccall gc_safe = true $(py.PyObject_GetIter)(obj::PyObjectPtr)::PyObjectPtr
    rc = false

    if iter != C_NULL
        tail = PL_new_term_ref(ld)
        head = PL_new_term_ref(ld)

        rc = tail != 0 && head != 0 && PL_unify_functor(ld, t, mk_sym(T, :py_set), 1)
        if rc
            _PL_get_arg(ld, 1, t, tail)

            while rc
                item = @ccall gc_safe = true $(py.PyIter_Next)(
                    iter::PyObjectPtr
                )::PyObjectPtr
                item == C_NULL && break
                rc =
                    PL_unify_list(ld, tail, head, tail) &&
                    py_unify(py, ld, head, item, flags)
                _unify_decref(py, item)
            end
            rc = rc && PL_unify_nil(ld, tail)

            PL_reset_term_refs(ld, tail)
        end
    end

    _unify_decref(py, iter)
    return rc
end

# PORT: janus.c py_unify_portable_dict
"Unify `t` with `{K:V, ...}` of the Python dict `obj`, or with `py({})` when it is empty."
function py_unify_portable_dict(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    gd = _query_gd(ld)
    py_key = Ref{PyObjectPtr}(C_NULL)
    py_value = Ref{PyObjectPtr}(C_NULL)
    i = Ref{Cssize_t}(0)

    dict_next =
        () ->
            ccall(
                py.PyDict_Next, Cint,
                (PyObjectPtr, Ref{Cssize_t}, Ref{PyObjectPtr}, Ref{PyObjectPtr}),
                obj, i, py_key, py_value
            ) != 0

    if !dict_next()
        return PL_unify_term(
            gd, ld, t, PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, :py), 1),
            PL_ATOM, mk_sym(T, Symbol("{}"))
        )
    end

    pl_kv = PL_new_term_ref(ld)
    tail = PL_new_term_ref(ld)
    pl_av = PL_new_term_refs(ld, 2)
    (pl_kv == 0 || tail == 0 || pl_av == 0) && return false
    tmp = pl_av + 0
    curl1 = PL_new_functor(ld, mk_sym(T, Symbol("{}")), 1)
    PL_unify_term(gd, ld, t, PL_FUNCTOR, curl1, PL_TERM, tail) || return false
    comma2 = PL_new_functor(ld, mk_sym(T, Symbol(",")), 2)
    key_value2 = PL_new_functor(ld, mk_sym(T, :(:)), 2)

    while true
        if !PL_put_variable(ld, pl_av + 0) ||
            !PL_put_variable(ld, pl_av + 1) ||
            !py_unify(py, ld, pl_av + 0, py_key[], flags) ||
            !py_unify(py, ld, pl_av + 1, py_value[], flags) ||
            !PL_cons_functor_v(ld, pl_kv, key_value2, pl_av)
            return false                            # pl_kv is now Key:Value
        end

        dict_next() || return PL_unify(ld, tail, pl_kv)

        if !PL_put_variable(ld, tmp) ||
            !PL_unify_term(
                gd, ld, tail, PL_FUNCTOR, comma2, PL_TERM, pl_kv, PL_TERM, tmp
            ) ||
            !PL_put_term(ld, tail, tmp)
            return false
        end
    end
end

# PORT: janus.c py_unify_dict
# A SWI-Prolog dict when the keys allow it, else the `{k:v, ...}` form (when `fid` is not 0, after a rewind).
# `PyDict_Next` may return more entries than `PyDict_Size` said, so the value references are extended.
"Unify `t` with the dict of the Python dict `obj`."
function py_unify_dict(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16, fid::Int
)::Bool where {T}
    (flags & PYU_CURL) != 0 && return py_unify_portable_dict(py, ld, t, obj, flags)

    size = Int(ccall(py.PyDict_Size, Cssize_t, (PyObjectPtr,), obj))
    pl_dict = PL_new_term_ref(ld)
    pl_keys = T[]                                   # difference 7
    rc = false
    failed = false                                  # the C's `goto out`
    i = Ref{Cssize_t}(0)
    pli = 0
    py_key = Ref{PyObjectPtr}(C_NULL)
    py_value = Ref{PyObjectPtr}(C_NULL)
    invalid_keys = false

    pl_dict == 0 && return false
    pl_values = PL_new_term_refs(ld, size)
    pl_values == 0 && return false

    while ccall(
        py.PyDict_Next, Cint,
        (PyObjectPtr, Ref{Cssize_t}, Ref{PyObjectPtr}, Ref{PyObjectPtr}),
        obj, i, py_key, py_value
    ) != 0
        if pli == size
            ext = div(size, 2)
            ext == 0 && (ext = 1)

            nv = PL_new_term_refs(ld, ext)          # the next chunk, when py_unify() leaves none
            if nv == 0
                failed = true
                break
            end
            @assert nv == pl_values + size
            size += ext
        end

        key = py_key[]
        if _unify_has_flag(py, key, _UNIFY_TPFLAGS_UNICODE)
            len = Ref{Cssize_t}(0)
            s = ccall(
                py.PyUnicode_AsWideCharString, Ptr{UInt32}, (PyObjectPtr, Ref{Cssize_t}),
                key, len
            )
            if check_error(py, ld, PyObjectPtr(s)) == C_NULL
                failed = true
                break
            end
            wide = copy(unsafe_wrap(Vector{UInt32}, s, Int(len[])))
            atom = PL_new_atom_wchars(ld, length(wide), wide)
            ccall(py.PyMem_Free, Cvoid, (Ptr{Cvoid},), s)
            if atom === nothing
                failed = true
                break
            end
            push!(pl_keys, atom)
        elseif _unify_has_flag(py, key, _UNIFY_TPFLAGS_LONG)
            overflow = Ref{Cint}(0)
            n = Int64(
                ccall(
                    py.PyLong_AsLongLongAndOverflow, Clonglong, (PyObjectPtr, Ref{Cint}),
                    key,
                    overflow
                )
            )
            if overflow[] != 0 ||
                (n == -1 && ccall(py.PyErr_Occurred, PyObjectPtr, ()) != C_NULL) ||
                _PL_cons_small_int(n) == 0
                @ccall gc_safe = true $(py.PyErr_Clear)()::Cvoid
                invalid_keys = true
                break
            end
            push!(pl_keys, mk_gnd(T, n))
        else
            invalid_keys = true
            break
        end
        if !py_unify(py, ld, pl_values + pli, py_value[], flags)
            failed = true
            break
        end
        pli += 1
    end

    if !failed && !invalid_keys
        rc =
            PL_put_dict(ld, pl_dict, mk_sym(T, :py), pli, pl_keys, pl_values) &&
            PL_unify(ld, t, pl_dict)
    end

    if invalid_keys
        if fid != 0
            PL_rewind_foreign_frame(ld, fid)
            return py_unify_portable_dict(py, ld, t, obj, flags)
        else
            rc = PL_representation_error(ld, "py_dict_key")
        end
    end

    return rc
end

# PORT: janus.c py_unify_constant
"Unify `t` with `@(c)`."
function py_unify_constant(ld::PL_local_data{T}, t::term_t, c::T)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t, PL_FUNCTOR, PL_new_functor(ld, mk_sym(T, Symbol("@")), 1),
        PL_ATOM, c
    )
end

# Conversion between Python and Prolog is recursive. The Python recursion limit keeps deeply nested or cyclic data from
# exhausting the C stack: a Python RecursionError.

# PORT: janus.c raise_recursion_error
# SYNC: 10.1.21 (packages-swipy 459af9c)
"""
Raise `error(python_error('RecursionError', Value), _)` for the pending Python exception; the result is false.
`check_error` cannot be used, it converts the error with `py_unify`, which would hit the recursion limit again.
"""
function raise_recursion_error(py::py_api_t, ld::PL_local_data{T})::Bool where {T}
    type = Ref{PyObjectPtr}(C_NULL)
    value = Ref{PyObjectPtr}(C_NULL)
    stack = Ref{PyObjectPtr}(C_NULL)
    ccall(
        py.PyErr_Fetch, Cvoid,
        (Ref{PyObjectPtr}, Ref{PyObjectPtr}, Ref{PyObjectPtr}), type, value, stack
    )
    ex = PL_new_term_ref(ld)
    ctx = ex != 0 ? PL_new_term_ref(ld) : 0
    av = ctx != 0 ? PL_new_term_refs(ld, 2) : 0
    rc =
        av != 0 &&
        PL_put_atom_chars(ld, av + 0, codeunits("RecursionError")) &&
        (
            if value[] != C_NULL
                unify_py_obj(ld, av + 1, value[])
            else
                PL_unify_atom(ld, av + 1, mk_sym(T, :none))
            end
        ) &&
        PL_cons_functor_v(ld, ex, PL_new_functor(ld, mk_sym(T, :python_error), 2), av) &&
        PL_cons_functor(ld, ex, PL_new_functor(ld, mk_sym(T, :error), 2), ex, ctx)
    for o in (type[], value[], stack[])             # Py_XDECREF
        o != C_NULL && (@ccall gc_safe = true $(py.Py_DecRef)(o::PyObjectPtr)::Cvoid)
    end

    rc && PL_raise_exception(ld, ex)
    return false
end

# ORIGINAL: `Py_EnterRecursiveCall(where)` of `py_unify` and `py_from_prolog`, with the look at the stack that Python 3.14 makes there itself.
# DIVERGES: the libpython in use, 3.12, lets 10000 calls in and does not look at the stack (Include/cpython/pystate.h, `C_RECURSION_LIMIT`), so
# upstream counts on frames that let 10000 levels fit the 8 MB of a thread. Here a level of nested lists takes 496 bytes to Prolog and 1072 to
# Python, of dicts 736 and 1888 (measured at -O2; at -O0 1200, 2944, 2128 and 4048). In the 8 MiB of a thread, of which `C_STACK_RESERVE` is not
# counted, a list therefore converts to Python down to about 6800 levels, a dict to about 3800, where swipl reaches 10000; lists to Prolog reach
# 10000 here too. Past the level that fits the answer is the one swipl gives past 10000, with the text of Python 3.12.
"Enter one more level of a conversion; false, with Python's `RecursionError` set, when Python's limit is reached or the stack of the thread is low."
function _py_enter_recursive_call(
    py::py_api_t, ld::PL_local_data{T}, what::String
)::Bool where {T}
    if stack_avail(ld) < C_STACK_MIN
        exc = unsafe_load(Ptr{PyObjectPtr}(py.PyExc_RecursionError))
        @ccall gc_safe = true $(py.PyErr_SetString)(
            exc::PyObjectPtr, ("maximum recursion depth exceeded" * what)::Cstring
        )::Cvoid
        return false
    end
    return (@ccall gc_safe = true $(py.Py_EnterRecursiveCall)(what::Cstring)::Cint) == 0
end

# PORT: janus.c py_unify
# SYNC: 10.1.21 (packages-swipy 459af9c)
"Unify `t` with the Prolog term of the Python object `obj`, as `flags` say, within Python's recursion limit."
function py_unify(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    _py_enter_recursive_call(py, ld, " while converting a Python object to Prolog") ||
        return raise_recursion_error(py, ld)
    rc = py_unify_guarded(py, ld, t, obj, flags)
    ccall(py.Py_LeaveRecursiveCall, Cvoid, ())

    return rc
end

# PORT: janus.c py_unify_guarded
# What cannot be converted, or fails to convert with no Prolog exception, is passed as a `py` blob.
"Unify `t` with the Prolog term of the Python object `obj`, as `flags` say."
function py_unify_guarded(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::PyObjectPtr, flags::UInt16
)::Bool where {T}
    rc = -1

    if obj == C_NULL
        check_error(py, ld, obj)
        return false
    end

    obj == py._Py_NoneStruct && return py_unify_constant(ld, t, mk_sym(T, :none))
    if _unify_type_of(obj) == py.PyBool_Type
        truth = ccall(py.PyLong_AsLong, Clong, (PyObjectPtr,), obj) != 0
        return py_unify_constant(ld, t, mk_sym(T, Symbol(truth ? "true" : "false")))
    end

    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false

    if (flags & PYU_OBJ) != 0                       # py_object(true) effective
        tp = _unify_type_of(obj)
        if tp == py.PyLong_Type
            rc = Int(py_unify_long(py, ld, t, obj))
        elseif tp == py.PyFloat_Type
            f = ccall(py.PyFloat_AsDouble, Cdouble, (PyObjectPtr,), obj)
            rc = Int(PL_unify_float(ld, t, f))
        elseif tp == py.PyUnicode_Type
            rc = Int(py_unify_unicode(py, ld, t, obj, flags))
        elseif tp == py.PyTuple_Type
            rc = Int(py_unify_tuple(py, ld, t, obj, flags))
        end
    else
        if _unify_has_flag(py, obj, _UNIFY_TPFLAGS_LONG)
            rc = Int(py_unify_long(py, ld, t, obj))
        elseif _unify_is_a(py, obj, py.PyFloat_Type)
            f = ccall(py.PyFloat_AsDouble, Cdouble, (PyObjectPtr,), obj)
            rc = Int(PL_unify_float(ld, t, f))
        elseif _unify_has_flag(py, obj, _UNIFY_TPFLAGS_UNICODE)
            rc = Int(py_unify_unicode(py, ld, t, obj, flags))
        elseif _unify_has_flag(py, obj, _UNIFY_TPFLAGS_TUPLE)
            rc = Int(py_unify_tuple(py, ld, t, obj, flags))
        elseif _unify_has_flag(py, obj, _UNIFY_TPFLAGS_DICT)
            rc = Int(py_unify_dict(py, ld, t, obj, flags, fid))
        elseif ccall(py.PyIter_Check, Cint, (PyObjectPtr,), obj) != 0
            rc = Int(py_unify_iter(py, ld, t, obj, flags))
        elseif ccall(py.PySequence_Check, Cint, (PyObjectPtr,), obj) != 0
            rc = Int(py_unify_sequence(py, ld, t, obj, flags))
        elseif _unify_is_a(py, obj, py.PySet_Type)
            rc = Int(py_unify_set(py, ld, t, obj, flags))
        elseif (flags & PYU_ERROR) == 0             # cannot be called with an error around
            if (@ccall gc_safe = true $(py.PyObject_IsInstance)(
                obj::PyObjectPtr, func_Fraction(py, ld)::PyObjectPtr
            )::Cint) != 0
                rc = Int(py_unify_fraction(py, ld, t, obj))
            elseif PyEnum_Check(py, ld, obj) != 0
                rc = Int(py_unify_enum(py, ld, t, obj))
            elseif py_is_record(py, ld, obj)
                rc = Int(py_unify_record(py, ld, t, obj))
            end
        end
    end

    # conversion failed on a Python error: retry as reference
    if rc == 0 && PL_exception(ld, 0) == 0
        @ccall gc_safe = true $(py.PyErr_Clear)()::Cvoid
        PL_rewind_foreign_frame(ld, fid)
        rc = -1
    end

    PL_close_foreign_frame(ld, fid)

    rc == -1 && return unify_py_obj(ld, t, obj)

    return rc != 0
end
