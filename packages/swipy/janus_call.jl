# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ d554b7d5d28d
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS6: evaluate, unchain, the conversion options, py_call/1,2,3 and py_setattr/3 (janus.c lines 1889-2025 and
# 2081-2262).  Written by other pieces and called here by the C's names:
# py_gil_ensure(ld), py_gil_release(state), get_py_initial_target(py, ld, t, error::Bool),
# builtin_function(py, ld, builtins, fname), py_scope(py, ld, fname), py_from_prolog(py, ld, t, obj::Ref) and
# py_add_to_dict(ld, key, value, (py, dict)).  janus.c's `atom_domain_error` is the function of that name in
# src/pl-load.jl, which raises the same error.
#
# The differences from upstream are janus.jl's: the api and the engine are arguments, the C's statics for atoms and
# functors are made where they are used, and C's `PyObject **` is a `Ref`.  `_PyTuple_Resize` is taken as present
# (upstream's `HAVE__PYTUPLE_RESIZE` branch).  `PL_STRINGS_MARK`/`PL_STRINGS_RELEASE` have no counterpart: Julia's GC
# owns the text.

# No upstream twin: janus.jl's difference 1, for the symbols of libpython this piece adds.
"The functions of libpython that evaluation and `py_setattr/3` call beyond `py_api_t`'s."
struct janus_call_api_t
    base::py_api_t
    PyDict_New::Ptr{Cvoid}
    PyObject_Call::Ptr{Cvoid}
    PyObject_SetAttrString::Ptr{Cvoid}
    _PyTuple_Resize::Ptr{Cvoid}
end

# ORIGINAL: difference 1.
"Look up `janus_call_api_t`'s symbols; `nothing` when one of them is missing."
function janus_call_load_api(base::py_api_t)::Union{Nothing, janus_call_api_t}
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL && continue
        symbols = fieldnames(janus_call_api_t)[2:end]
        addresses = map(s -> PL_dlsym(handle, String(s)), symbols)
        any(==(C_NULL), addresses) && return nothing
        return janus_call_api_t(base, addresses...)
    end
    return nothing
end

# ORIGINAL: the addresses found, per process as the interpreter is.
const janus_call_api_cache = Ref{Union{Nothing, janus_call_api_t}}(nothing)

# ORIGINAL: difference 1. `py_eval` and `py_setattr` are given a `py_api_t`, the further symbols are looked up once.
"The `janus_call_api_t` of `py`; `nothing`, with `existence_error(library, _)` raised, when a symbol is missing."
function _janus_call_api(
    py::py_api_t, ld::PL_local_data{T}
)::Union{Nothing, janus_call_api_t} where {T}
    cached = janus_call_api_cache[]
    cached !== nothing && cached.base === py && return cached
    loaded = janus_call_load_api(py)
    if loaded === nothing
        culprit = PL_new_term_ref(ld)
        PL_put_atom(ld, culprit, mk_sym(T, Symbol(PY_LIBRARIES[1]))) &&
            PL_existence_error(ld, "library", culprit)
        return nothing
    end
    janus_call_api_cache[] = loaded
    return loaded
end

# PORT: janus.c py_eval
# `obj` is `C_NULL` for a builtin or a first target.  The result is a new reference.
"Evaluate `func` on the Python object `obj`."
function py_eval(
    py::py_api_t, ld::PL_local_data{T}, obj::PyObjectPtr, func::term_t
)::PyObjectPtr where {T}
    py_res = PyObjectPtr(C_NULL)

    if obj == C_NULL
        target = get_py_initial_target(py, ld, func, false)
        target == C_NULL || return target
        PL_exception(ld, 0) != 0 && return PyObjectPtr(C_NULL)
    end

    attr = obj != C_NULL ? PL_get_chars(ld, func, CVT_ATOM) : nothing
    if attr !== nothing
        text = push!(copy(attr), 0x00)
        value = @ccall gc_safe = true $(py.PyObject_GetAttrString)(
            obj::PyObjectPtr, text::Ptr{UInt8}
        )::PyObjectPtr
        return check_error(py, ld, value)
    end

    name_arity = PL_get_name_arity(ld, func)
    if name_arity === nothing
        PL_type_error(ld, "py_callable", func)
        return PyObjectPtr(C_NULL)
    end
    fname, arity = name_arity
    api = _janus_call_api(py, ld)
    api === nothing && return PyObjectPtr(C_NULL)

    py_func = PyObjectPtr(C_NULL)
    py_argv = Ref{PyObjectPtr}(C_NULL)
    py_kws = PyObjectPtr(C_NULL)

    if obj != C_NULL && obj != ccall(py.PyEval_GetBuiltins, PyObjectPtr, ())
        fn = PL_atom_mbchars(ld, fname, UInt32(REP_UTF8) | CVT_EXCEPTION)
        if fn !== nothing
            text = push!(copy(fn[2]), 0x00)
            value = @ccall gc_safe = true $(py.PyObject_GetAttrString)(
                obj::PyObjectPtr, text::Ptr{UInt8}
            )::PyObjectPtr
            py_func = check_error(py, ld, value)
        end
    else
        if _sym_is(fname, :globals) || _sym_is(fname, :locals)
            return py_scope(py, ld, fname)          # locals() or globals()
        end
        py_func = builtin_function(py, ld, obj, fname)
    end
    py_func == C_NULL && @goto out

    arg = PL_new_term_ref(ld)

    i = 0
    while i < arity
        _PL_get_arg(ld, i + 1, func, arg)
        if PL_is_functor(ld, arg, mk_sym(T, :(=)), 2)
            py_kws = @ccall gc_safe = true $(api.PyDict_New)()::PyObjectPtr
            k = PL_new_term_ref(ld)
            v = PL_new_term_ref(ld)

            if py_argv[] != C_NULL
                if ccall(
                    api._PyTuple_Resize, Cint, (Ref{PyObjectPtr}, Cssize_t), py_argv, i
                ) == -1
                    check_error(py, ld, py_argv[])
                    @goto out
                end
            else
                py_argv[] = check_error(
                    py, ld,
                    (@ccall gc_safe = true $(py.PyTuple_New)(
                        0::Cssize_t
                    )::PyObjectPtr)
                )
                py_argv[] == C_NULL && @goto out
            end

            while i < arity
                _PL_get_arg(ld, i + 1, func, arg)
                if PL_is_functor(ld, arg, mk_sym(T, :(=)), 2)
                    _PL_get_arg(ld, 1, arg, k)
                    _PL_get_arg(ld, 2, arg, v)
                    py_add_to_dict(ld, k, v, (py, py_kws)) != 0 && @goto out
                else
                    PL_domain_error(ld, "py_keyword_arg", arg)
                    @goto out
                end
                i += 1
            end
        else
            if py_argv[] == C_NULL
                py_argv[] = check_error(
                    py, ld,
                    (@ccall gc_safe = true $(py.PyTuple_New)(
                        arity::Cssize_t
                    )::PyObjectPtr)
                )
                py_argv[] == C_NULL && @goto out
            end

            py_arg = Ref{PyObjectPtr}(C_NULL)
            py_from_prolog(py, ld, arg, py_arg) || @goto out
            ccall(
                py.PyTuple_SetItem, Cint, (PyObjectPtr, Cssize_t, PyObjectPtr),
                py_argv[], i, py_arg[]
            )
        end
        i += 1
    end
    PL_reset_term_refs(ld, arg)

    value = if py_argv[] == C_NULL && py_kws == C_NULL
        @ccall gc_safe = true $(py.PyObject_CallObject)(
            py_func::PyObjectPtr, py_argv[]::PyObjectPtr
        )::PyObjectPtr
    else
        @ccall gc_safe = true $(api.PyObject_Call)(
            py_func::PyObjectPtr, py_argv[]::PyObjectPtr, py_kws::PyObjectPtr
        )::PyObjectPtr
    end
    py_res = check_error(py, ld, value)

    @label out
    @ccall gc_safe = true $(py.Py_DecRef)(py_argv[]::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(py.Py_DecRef)(py_kws::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(py.Py_DecRef)(py_func::PyObjectPtr)::Cvoid

    return py_res
end

# PORT: janus.c unchain
# `call` is written to, so it is a copy of an argument term.  `py_target[]` holds a new reference.
"Evaluate the `a:b:c():...` chain of `call` into `py_target`, leaving the final call or attribute in `call`."
function unchain(
    py::py_api_t, ld::PL_local_data{T}, call::term_t, py_target::Ref{PyObjectPtr}
)::Bool where {T}
    on = PL_new_term_ref(ld)
    rc = true

    while PL_is_functor(ld, call, mk_sym(T, :(:)), 2)
        _PL_get_arg(ld, 1, call, on)
        _PL_get_arg(ld, 2, call, call)

        next = py_eval(py, ld, py_target[], on)

        @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
        py_target[] = next
        if next == C_NULL
            rc = false
            break
        end
    end

    PL_reset_term_refs(ld, on)

    return rc
end

# PORT: janus.c pycall_options
"The options of `py_call/3`."
const pycall_options = (
    PL_option_t(:py_string_as, OPT_ATOM),
    PL_option_t(:py_dict_as, OPT_ATOM),
    PL_option_t(:py_object, OPT_BOOL)
)

# PORT: janus.c get_conversion_options
# `options` is 0 when the caller has none.  `flags[]` keeps what was set before an option that fails.
"Apply the options of `py_call/3` to the `PYU_*` `flags`."
function get_conversion_options(
    ld::PL_local_data{T}, options::term_t, flags::Ref{UInt16}
)::Bool where {T}
    options == 0 && return true

    values = PL_scan_options(ld, options, 0, "py_call_options", pycall_options)
    values === nothing && return false
    string_as, dict_as, py_object = values[1], values[2], values[3]

    if py_object isa Bool
        if py_object
            flags[] |= PYU_OBJ
        else
            flags[] &= ~PYU_OBJ
        end
    end
    if string_as isa T
        f = flags[] & ~PYU_SMASK
        if _sym_is(string_as, :atom)
            f |= PYU_ATOM
        elseif _sym_is(string_as, :string)
            f |= PYU_STRING
        elseif _sym_is(string_as, :codes)
            f |= PYU_CODES
        elseif _sym_is(string_as, :chars)
            f |= PYU_CHARS
        else
            return atom_domain_error(ld, "py_string_as", string_as)
        end
        flags[] = f
    end
    if dict_as isa T
        if _sym_is(dict_as, :dict)
            flags[] &= ~PYU_CURL
        elseif _sym_is(dict_as, Symbol("{}"))
            flags[] |= PYU_CURL
        else
            return atom_domain_error(ld, "py_dict_as", dict_as)
        end
    end

    return true
end

# PORT: janus.c said_deprecated_setattr
# Whether the deprecation message of `py_call(Obj:Attr = Value)` was given.
const said_deprecated_setattr = Ref(false)

# PORT: janus.c py_call3
# `result` and `options` are 0 for `py_call/1` and `py_call/2`.
# DIVERGES: the message upstream prints with `Sdprintf` is collected on the local data's `messages`
# (`_qlf_Sdprintf!`), as the kernel's other `Sdprintf` lines are.
"`py_call(+Call, -Return, +Options)`: evaluate `Call` in Python."
function py_call3(
    ld::PL_local_data{T}, Call::term_t, result::term_t, options::term_t
)::Bool where {T}
    py_target = Ref{PyObjectPtr}(C_NULL)
    call = PL_copy_term_ref(ld, Call)
    val = 0
    uflags = Ref{UInt16}(0x0000)

    get_conversion_options(ld, options, uflags) || return false

    if PL_is_functor(ld, call, mk_sym(T, :(=)), 2)
        val = PL_new_term_ref(ld)
        _PL_get_arg(ld, 2, call, val)
        _PL_get_arg(ld, 1, call, call)
        if !said_deprecated_setattr[]
            said_deprecated_setattr[] = true
            _qlf_Sdprintf!(
                ld,
                "Deprecated: instead of py_call(Obj:Attr = Value), " *
                "use py_setattr(Obj,Attr,Value)"
            )
        end
    end

    state = py_gil_ensure(ld)
    state === nothing && return false
    return _py_holding_gil(_py_call3_held, state, ld, call, val, result, uflags, py_target)
end

# ORIGINAL (S13JANREC): the part of `py_call3` between `py_gil_ensure` and `py_gil_release`.
"The part of `py_call3` that holds the GIL: `state` is given back at the end."
function _py_call3_held(
    state::py_gil_state, ld::PL_local_data{T}, call::term_t, val::term_t, result::term_t,
    uflags::Ref{UInt16}, py_target::Ref{PyObjectPtr}
)::Bool where {T}
    py = janus_statics.api
    py === nothing && return false

    rc = unchain(py, ld, call, py_target)

    if rc
        if val != 0                                 # py_target:attr = val
            if py_target[] != C_NULL
                attr = PL_get_chars(ld, call, CVT_ATOM | CVT_EXCEPTION)
                rc = attr !== nothing
                if attr !== nothing
                    api = _janus_call_api(py, ld)
                    py_val = Ref{PyObjectPtr}(C_NULL)
                    rc = api !== nothing && py_from_prolog(py, ld, val, py_val)
                    if api !== nothing && rc
                        text = push!(copy(attr), 0x00)
                        if (@ccall gc_safe = true $(api.PyObject_SetAttrString)(
                            py_target[]::PyObjectPtr,
                            text::Ptr{UInt8},
                            py_val[]::PyObjectPtr
                        )::Cint) == -1
                            rc = check_error(py, ld, PyObjectPtr(C_NULL)) != C_NULL
                        end
                        if rc && result != 0
                            rc = py_unify_constant(ld, result, mk_sym(T, :none))
                        end
                    end
                    @ccall gc_safe = true $(py.Py_DecRef)(py_val[]::PyObjectPtr)::Cvoid
                end
            else
                rc = PL_domain_error(ld, "py_attribute", call)
            end
        else
            py_res = py_eval(py, ld, py_target[], call)

            @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
            py_target[] = py_res
            rc = py_target[] != C_NULL
            if rc && result != 0
                rc = py_unify(py, ld, result, py_target[], uflags[])
            end
        end
    end

    @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
    py_gil_release(state)

    return rc
end

# PORT: janus.c py_call2
"`py_call(+Call, -Return)`."
function py_call2(ld::PL_local_data{T}, Call::term_t, Ret::term_t)::Bool where {T}
    return py_call3(ld, Call, Ret, 0)
end

# PORT: janus.c py_call1
"`py_call(+Call)`."
function py_call1(ld::PL_local_data{T}, Call::term_t)::Bool where {T}
    return py_call3(ld, Call, 0, 0)
end

# PORT: janus.c py_setattr
"`py_setattr(+On, +Name, +Value)`: set an attribute of a Python object."
function py_setattr(
    ld::PL_local_data{T}, On::term_t, name::term_t, value::term_t
)::Bool where {T}
    on = PL_copy_term_ref(ld, On)
    py_target = Ref{PyObjectPtr}(C_NULL)

    state = py_gil_ensure(ld)
    state === nothing && return false
    return _py_holding_gil(_py_setattr_held, state, ld, on, name, value, py_target)
end

# ORIGINAL (S13JANREC): the part of `py_setattr` between `py_gil_ensure` and `py_gil_release`.
"The part of `py_setattr` that holds the GIL: `state` is given back at the end."
function _py_setattr_held(
    state::py_gil_state, ld::PL_local_data{T}, on::term_t, name::term_t, value::term_t,
    py_target::Ref{PyObjectPtr}
)::Bool where {T}
    py = janus_statics.api
    py === nothing && return false

    unchain(py, ld, on, py_target)
    next = py_eval(py, ld, py_target[], on)
    @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
    py_target[] = next
    rc = py_target[] != C_NULL

    if rc
        attr = PL_get_chars(ld, name, CVT_ATOM | UInt32(REP_UTF8) | CVT_EXCEPTION)
        rc = attr !== nothing
        if attr !== nothing
            api = _janus_call_api(py, ld)
            py_val = Ref{PyObjectPtr}(C_NULL)
            rc = api !== nothing && py_from_prolog(py, ld, value, py_val)
            if api !== nothing && rc
                text = push!(copy(attr), 0x00)
                if (@ccall gc_safe = true $(api.PyObject_SetAttrString)(
                    py_target[]::PyObjectPtr, text::Ptr{UInt8}, py_val[]::PyObjectPtr
                )::Cint) == -1
                    rc = check_error(py, ld, PyObjectPtr(C_NULL)) != C_NULL
                end
            end
            @ccall gc_safe = true $(py.Py_DecRef)(py_val[]::PyObjectPtr)::Cvoid
        end
    end

    @ccall gc_safe = true $(py.Py_DecRef)(py_target[]::PyObjectPtr)::Cvoid
    py_gil_release(state)

    return rc
end
