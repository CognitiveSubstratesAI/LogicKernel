# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ 96e02ac79f99
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS4: Prolog to Python (janus.c lines 1129-1558). Written by other pieces and called here by the C's names:
# func_Fraction(py, ld), py_record(py, ld, t), unchain(py, ld, call, py_target::Ref) and
# py_eval(py, ld, target, call).  The functions of libpython called here are fields of
# `py_api_t`, among them: PyBool_FromLong PyDict_New PyDict_SetItem PyDict_SetItemString
# PyFloat_FromDouble PyList_New PyList_SetItem PyLong_FromLongLong PyLong_FromString
# PyObject_CallObject PySet_Add PySet_New PyTuple_New PyTuple_SetItem
# PyUnicode_FromStringAndSize, and the object _Py_NoneStruct (C's Py_None).
#
# The differences from upstream are janus.jl's: the api and the engine are arguments, and
# the C's statics for atoms and functors are made where they are used.  C's `PyObject
# **obj` is a `Ref`, set only where the C sets `*obj`.
# `PL_STRINGS_MARK`/`PL_STRINGS_RELEASE` have no counterpart: Julia's GC owns the text.

# PORT: janus.c py_add_to_dict
# The `PL_for_dict` callback; `closure` is `(api, dict)`.
"Add a `key`-`value` pair of a Prolog dict to a Python dict; non-zero stops."
function py_add_to_dict(
    ld::PL_local_data{T}, key::term_t, value::term_t,
    closure::Tuple{py_api_t, PyObjectPtr}
)::Int where {T}
    py, py_dict = closure
    py_value = Ref{PyObjectPtr}(C_NULL)
    py_key = Ref{PyObjectPtr}(C_NULL)
    rc = 1

    if py_from_prolog(py, ld, value, py_value)
        s = PL_get_chars(ld, key, CVT_ATOM)
        converted = true
        if s !== nothing
            text = push!(copy(s), 0x00)
            rc = Int(
                @ccall gc_safe = true $(py.PyDict_SetItemString)(
                    py_dict::PyObjectPtr, text::Ptr{UInt8}, py_value[]::PyObjectPtr
                )::Cint
            )
        elseif py_from_prolog(py, ld, key, py_key)
            rc = Int(
                @ccall gc_safe = true $(py.PyDict_SetItem)(
                    py_dict::PyObjectPtr, py_key[]::PyObjectPtr, py_value[]::PyObjectPtr
                )::Cint
            )
        else
            converted = false                       # not a Python error
        end
        converted && rc != 0 && check_error(py, ld, py_value[])
    end

    @ccall gc_safe = true $(py.Py_DecRef)(py_value[]::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(py.Py_DecRef)(py_key[]::PyObjectPtr)::Cvoid

    return rc
end

# PORT: janus.c add_prolog_key_value_to_dict
# `FUNCTOR_key_value2` is `:/2`. A false result has dropped the reference to `py_dict`.
"Add the `Key:Value` term `tuple` to `py_dict`."
function add_prolog_key_value_to_dict(
    py::py_api_t, ld::PL_local_data{T}, py_dict::PyObjectPtr, tuple::term_t, key::term_t,
    value::term_t
)::Bool where {T}
    if PL_is_functor(ld, tuple, mk_sym(T, :(:)), 2)
        _PL_get_arg(ld, 1, tuple, key)
        _PL_get_arg(ld, 2, tuple, value)
        py_key = Ref{PyObjectPtr}(C_NULL)
        py_value = Ref{PyObjectPtr}(C_NULL)
        rc = Cint(0)

        ok = py_from_prolog(py, ld, key, py_key) &&
             py_from_prolog(py, ld, value, py_value)
        if ok
            rc = @ccall gc_safe = true $(py.PyDict_SetItem)(
                py_dict::PyObjectPtr, py_key[]::PyObjectPtr, py_value[]::PyObjectPtr
            )::Cint
        end
        if !ok || rc != 0
            rc == -1 && check_error(py, ld, C_NULL)
            @ccall gc_safe = true $(py.Py_DecRef)(py_dict::PyObjectPtr)::Cvoid
            @ccall gc_safe = true $(py.Py_DecRef)(py_key[]::PyObjectPtr)::Cvoid
            @ccall gc_safe = true $(py.Py_DecRef)(py_value[]::PyObjectPtr)::Cvoid
            return false
        end
        return true
    else
        @ccall gc_safe = true $(py.Py_DecRef)(py_dict::PyObjectPtr)::Cvoid
        return PL_type_error(ld, "py_key_value", tuple)
    end
end

# PORT: janus.c py_empty_dict
"Set `obj` to a new empty Python dict."
function py_empty_dict(
    py::py_api_t, ld::PL_local_data, obj::Ref{PyObjectPtr}
)::Bool
    py_dict = check_error(py, ld, (@ccall gc_safe = true $(py.PyDict_New)()::PyObjectPtr))

    py_dict == C_NULL && return false
    obj[] = py_dict
    return true
end

# PORT: janus.c py_from_prolog_curl
"Set `obj` to the Python dict of `{K1:V1, ...}` term `t`."
function py_from_prolog_curl(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::Ref{PyObjectPtr}
)::Bool where {T}
    iter = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    key = PL_new_term_ref(ld)
    value = head
    (iter == 0 || head == 0 || key == 0) && return false
    py_dict = check_error(py, ld, (@ccall gc_safe = true $(py.PyDict_New)()::PyObjectPtr))
    py_dict == C_NULL && return false

    _PL_get_arg(ld, 1, t, iter)
    while PL_is_functor(ld, iter, mk_sym(T, Symbol(",")), 2)
        _PL_get_arg(ld, 1, iter, head)
        _PL_get_arg(ld, 2, iter, iter)

        add_prolog_key_value_to_dict(py, ld, py_dict, head, key, value) || return false
    end
    add_prolog_key_value_to_dict(py, ld, py_dict, iter, key, value) || return false

    PL_reset_term_refs(ld, iter)
    obj[] = py_dict
    return true
end

# PORT: janus.c py_from_prolog_at1
"Set `obj` to the Python constant of `@(true)`, `@(false)` or `@(none)`."
function py_from_prolog_at1(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::Ref{PyObjectPtr}
)::Bool where {T}
    arg = PL_new_term_ref(ld)

    arg == 0 && return false
    _PL_get_arg(ld, 1, t, arg)
    a = PL_get_atom(ld, arg)
    if a !== nothing
        v = -1

        PL_reset_term_refs(ld, arg)

        if sym_key(a) == sym_key(mk_sym(T, Symbol("false")))
            v = 0
        elseif sym_key(a) == sym_key(mk_sym(T, Symbol("true")))
            v = 1
        end

        if v >= 0
            obj[] = check_error(
                py, ld, ccall(py.PyBool_FromLong, PyObjectPtr, (Clong,), v)
            )
            return obj[] != C_NULL
        end

        if sym_key(a) == sym_key(mk_sym(T, :none))
            ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), py._Py_NoneStruct)
            obj[] = py._Py_NoneStruct
            return true
        end
    end

    return PL_domain_error(ld, "py_constant", t)
end

# PORT: janus.c fix_ration_sep
"Change the `r` of a rational's text to `/`; false when there is none."
function fix_ration_sep(s::Vector{UInt8})::Bool
    sep = findfirst(==(UInt8('r')), s)
    sep === nothing && return false
    s[sep] = UInt8('/')
    return true
end

# PORT: janus.c py_fraction_from_rational
"Set `obj` to the `fractions.Fraction` of the rational `t`."
function py_fraction_from_rational(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::Ref{PyObjectPtr}
)::Bool where {T}
    rc = false
    argv = C_NULL

    constructor = func_Fraction(py, ld)
    s = constructor == C_NULL ? nothing :
        PL_get_chars(ld, t, CVT_RATIONAL | CVT_EXCEPTION)
    if s !== nothing && fix_ration_sep(s)
        argv = check_error(
            py, ld, (@ccall gc_safe = true $(py.PyTuple_New)(
                1::Cssize_t
            )::PyObjectPtr)
        )
        if argv != C_NULL
            text = push!(copy(s), 0x00)
            str = check_error(
                py, ld,
                GC.@preserve(
                    text,
                    ccall(
                        py.PyUnicode_FromString, PyObjectPtr, (Ptr{UInt8},), pointer(text)
                    )
                )
            )
            if str != C_NULL
                ccall(
                    py.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr),
                    argv, 0, str
                )
                f = check_error(
                    py, ld,
                    @ccall gc_safe = true $(py.PyObject_CallObject)(
                        constructor::PyObjectPtr, argv::PyObjectPtr
                    )::PyObjectPtr
                )
                if f != C_NULL
                    obj[] = f
                    rc = true
                end
            end
        end
    end
    @ccall gc_safe = true $(py.Py_DecRef)(argv::PyObjectPtr)::Cvoid

    return rc
end

# ORIGINAL: C's `PyUnicode_FromStringAndSize(s, len)` of a Julia byte vector.
"A new Python string of the UTF-8 bytes `s`."
function _py_unicode(py::py_api_t, s::Vector{UInt8})::PyObjectPtr
    return GC.@preserve s ccall(
        py.PyUnicode_FromStringAndSize, PyObjectPtr, (Ptr{UInt8}, Cssize_t), pointer(s),
        length(s)
    )
end

# PORT: janus.c py_from_prolog
# SYNC: 10.1.21 (packages-swipy 459af9c)
"Set `obj` to a new reference to the value of term `t`, within Python's recursion limit; false, raising, when it has none."
function py_from_prolog(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::Ref{PyObjectPtr}
)::Bool where {T}
    _py_enter_recursive_call(py, ld, " while converting a Prolog term to Python") ||
        return raise_recursion_error(py, ld)
    rc = py_from_prolog_guarded(py, ld, t, obj)
    ccall(py.Py_LeaveRecursiveCall, Cvoid, ())

    return rc
end

# PORT: janus.c py_from_prolog_guarded
# DIVERGES: in the `eval/1` branch the reference to `py_target` is dropped once, also when
# `py_eval` fails.
"Set `obj` to a new reference to the value of term `t`; false, raising, when it has none."
function py_from_prolog_guarded(
    py::py_api_t, ld::PL_local_data{T}, t::term_t, obj::Ref{PyObjectPtr}
)::Bool where {T}
    # #(Term) --> stringify
    if PL_is_functor(ld, t, mk_sym(T, Symbol("#")), 1)
        arg = PL_new_term_ref(ld)
        arg == 0 && return false
        _PL_get_arg(ld, 1, t, arg)
        done = false

        r = PL_get_nchars(ld, arg, REP_UTF8 | CVT_ALL | CVT_WRITE_CANONICAL)
        if r !== nothing
            obj[] = _py_unicode(py, r[2])
            done = true
        end
        PL_reset_term_refs(ld, arg)
        done && return obj[] != C_NULL
    end

    if PL_is_rational(ld, t)
        PL_is_integer(ld, t) || return py_fraction_from_rational(py, ld, t, obj)

        i = PL_get_int64(ld, t)
        if i !== nothing
            obj[] = ccall(py.PyLong_FromLongLong, PyObjectPtr, (Clonglong,), i)
            return true
        else
            s = PL_get_chars(ld, t, CVT_XINTEGER)
            s === nothing && return false
            text = push!(copy(s), 0x00)
            obj[] = GC.@preserve text ccall(
                py.PyLong_FromString, PyObjectPtr, (Ptr{UInt8}, Ptr{Ptr{UInt8}}, Cint),
                pointer(text), C_NULL, 16
            )
            return true
        end
    end
    if PL_is_float(ld, t)
        f = PL_get_float_ex(ld, t)
        if f !== nothing
            obj[] = ccall(py.PyFloat_FromDouble, PyObjectPtr, (Cdouble,), f)
            return true
        end

        return false
    end

    # Normal text representations.  Note that [] does not qualify in SWI-Prolog as an atom
    r = PL_get_nchars(ld, t, REP_UTF8 | CVT_ATOM | CVT_STRING)
    if r !== nothing
        obj[] = check_error(py, ld, _py_unicode(py, r[2]))
        return obj[] != C_NULL
    end

    type, len = PL_skip_list(ld, t)
    if type == PL_LIST
        tail = PL_copy_term_ref(ld, t)
        head = PL_new_term_ref(ld)
        (tail == 0 || head == 0) && return false
        list = check_error(
            py, ld, (@ccall gc_safe = true $(py.PyList_New)(
                len::Cssize_t
            )::PyObjectPtr)
        )
        list == C_NULL && return false
        rc = true

        i = 0
        while PL_get_list(ld, tail, head, tail)
            el = Ref{PyObjectPtr}(C_NULL)

            rc = py_from_prolog(py, ld, head, el)
            rc || break
            ccall(
                py.PyList_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr), list, i,
                el[]
            )
            i += 1
        end
        if rc
            obj[] = list
        else
            @ccall gc_safe = true $(py.Py_DecRef)(list::PyObjectPtr)::Cvoid
        end
        return rc
    end

    funct = PL_get_functor(ld, t)
    if funct !== nothing
        name, arity = funct

        PL_is_functor(ld, t, mk_sym(T, Symbol("@")), 1) &&
            return py_from_prolog_at1(py, ld, t, obj)

        if PL_is_functor(ld, t, mk_sym(T, :string), 1)
            a = PL_new_term_ref(ld)
            text = if a != 0 && PL_get_arg(ld, 1, t, a)
                PL_get_nchars(
                    ld, a, REP_UTF8 | CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION
                )
            else
                nothing
            end
            a != 0 && PL_reset_term_refs(ld, a)
            text === nothing && return false
            obj[] = check_error(py, ld, _py_unicode(py, text[2]))
            return obj[] != C_NULL
        end

        if PL_is_functor(ld, t, mk_sym(T, :py_set), 1)
            tail = PL_new_term_ref(ld)

            tail == 0 && return false
            _PL_get_arg(ld, 1, t, tail)
            if PL_skip_list(ld, tail)[1] == PL_LIST
                head = PL_new_term_ref(ld)
                head == 0 && return false
                set = check_error(
                    py, ld,
                    (@ccall gc_safe = true $(py.PySet_New)(
                        C_NULL::PyObjectPtr
                    )::PyObjectPtr)
                )
                rc = true

                set == C_NULL && return false

                while PL_get_list(ld, tail, head, tail)
                    el = Ref{PyObjectPtr}(C_NULL)

                    rc = py_from_prolog(py, ld, head, el)
                    rc || break
                    r_add = @ccall gc_safe = true $(py.PySet_Add)(
                        set::PyObjectPtr, el[]::PyObjectPtr
                    )::Cint
                    @ccall gc_safe = true $(py.Py_DecRef)(el[]::PyObjectPtr)::Cvoid
                    if r_add != 0
                        check_error(py, ld, C_NULL)
                        rc = false
                        break
                    end
                end
                if rc
                    obj[] = set
                else
                    @ccall gc_safe = true $(py.Py_DecRef)(set::PyObjectPtr)::Cvoid
                end

                return rc
            else
                return PL_type_error(ld, "py_set", t)
            end
        end

        if PL_is_dict(ld, t)
            py_dict = check_error(
                py, ld, (@ccall gc_safe = true $(py.PyDict_New)(
                )::PyObjectPtr)
            )

            py_dict == C_NULL && return false
            if PL_for_dict(ld, t, py_add_to_dict, (py, py_dict), 0) != 0
                @ccall gc_safe = true $(py.Py_DecRef)(py_dict::PyObjectPtr)::Cvoid
                return false
            end
            obj[] = py_dict
            return true
        end

        if PL_is_functor(ld, t, mk_sym(T, :py), 1)
            a = PL_new_term_ref(ld)

            a == 0 && return false
            _PL_get_arg(ld, 1, t, a)

            if PL_is_functor(ld, a, mk_sym(T, Symbol("{}")), 1)
                rc = py_from_prolog_curl(py, ld, a, obj)
            else
                c = PL_get_atom(ld, a)
                if c !== nothing && sym_key(c) == sym_key(mk_sym(T, Symbol("{}")))
                    rc = py_empty_dict(py, ld, obj)
                else
                    return PL_domain_error(ld, "py_term", t)        # goto error
                end
            end

            PL_reset_term_refs(ld, a)
            return rc
        end

        PL_is_functor(ld, t, mk_sym(T, Symbol("{}")), 1) &&
            return py_from_prolog_curl(py, ld, t, obj)

        # prolog(Term) --> record
        if PL_is_functor(ld, t, mk_sym(T, :prolog), 1)
            a = PL_new_term_ref(ld)
            a == 0 && return false
            _PL_get_arg(ld, 1, t, a)
            rec = py_record(py, ld, a)
            if rec != C_NULL
                PL_reset_term_refs(ld, a)
                obj[] = rec
                return true
            end
            return false
        end

        # -(a,b,...) --> Python tuple
        if sym_key(name) == sym_key(mk_sym(T, :-))
            tp = check_error(
                py, ld,
                (@ccall gc_safe = true $(py.PyTuple_New)(
                    arity::Cssize_t
                )::PyObjectPtr)
            )

            if tp != C_NULL
                arg = PL_new_term_ref(ld)

                if arg == 0
                    @ccall gc_safe = true $(py.Py_DecRef)(
                        tp::PyObjectPtr
                    )::Cvoid      # Py_CLEAR(tp)
                    return false
                end
                for i in 0:(arity - 1)
                    py_arg = Ref{PyObjectPtr}(C_NULL)

                    _PL_get_arg(ld, i + 1, t, arg)
                    if !py_from_prolog(py, ld, arg, py_arg)
                        @ccall gc_safe = true $(py.Py_DecRef)(tp::PyObjectPtr)::Cvoid
                        return false
                    end
                    # PyTuple_SetItem takes the reference over (SYNC: 11.1.3 d554b7d)
                    ccall(
                        py.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr),
                        tp, i, py_arg[]
                    )
                end
                PL_reset_term_refs(ld, arg)
                obj[] = tp
                return true
            end

            return false
        end

        if PL_is_functor(ld, t, mk_sym(T, :eval), 1)
            py_target = Ref{PyObjectPtr}(C_NULL)
            call = PL_new_term_ref(ld)

            if call != 0 && PL_get_arg(ld, 1, t, call) &&
                unchain(py, ld, call, py_target)
                py_res = py_eval(py, ld, py_target[], call)
                PL_reset_term_refs(ld, call)
                if py_res != C_NULL
                    @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
                    obj[] = py_res
                    return true
                end
            end

            @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
            return false
        end
    end

    o = get_py_obj(py, ld, t, false)
    if o != C_NULL
        obj[] = o
        return true
    end

    return PL_domain_error(ld, "py_term", t)                        # error:
end
