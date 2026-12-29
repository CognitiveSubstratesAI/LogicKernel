# UPSTREAM: swipl-devel packages/swipy/janus/janus.c @ d554b7d5d28d
# CLASS: code
# COPYRIGHT: Copyright (c)  2023-2024, SWI-Prolog Solutions b.v.
#
# S13JANUS7, piece P7: iteration, `py_with_gil`, `py_run`, `py_str`, `py_free`, `py_is_object`, yielding and resuming
# the GIL, `py_finalize` and the registration (janus.c lines 2264-2687). The entries are bound from
# `_EXT_JANUS_FIRST` (src/pl-ext.jl).
#
# The differences from upstream, cited by number below (janus.jl's and janus_init.jl's differences hold here too):
# (1) the functions of libpython this piece calls are in its own table, `janus_run_api_t`.
# (2) the engine is an argument.
# (3) DIVERGES: the state of `py_iter/2,3` lives in a process-wide pool behind a lock, and the context of the choice
#     point is its index, where upstream's is the address of a `malloc`ed copy. The index is not observable; the
#     `py_iter` rows of test/library/test_s13janus11_wb.pl go through it (not run).
# (4) `install_janus` makes no atoms and functors: a term is made where it is used. `uninstall_janus` has no `O_DEBUG`
#     build and does not call `py_finalize`.

# No upstream twin: difference 1.
"The functions of libpython that running code, iteration, yielding and finalising use."
struct janus_run_api_t
    base::py_api_t
    PyEval_SaveThread::Ptr{Cvoid}
    PyEval_RestoreThread::Ptr{Cvoid}
    PyGILState_Ensure::Ptr{Cvoid}
    PyGILState_Release::Ptr{Cvoid}
    Py_FinalizeEx::Ptr{Cvoid}
    PyObject_GetIter::Ptr{Cvoid}
    PyIter_Next::Ptr{Cvoid}
    PyObject_Str::Ptr{Cvoid}
    Py_CompileStringExFlags::Ptr{Cvoid}
    PyEval_EvalCode::Ptr{Cvoid}
    PyImport_AppendInittab::Ptr{Cvoid}
end

# ORIGINAL: difference 1.
"Look up `janus_run_api_t`'s symbols; `nothing` when libpython or one of the symbols is missing."
function janus_run_load_api()::Union{Nothing, janus_run_api_t}
    base = py_load_api()
    base === nothing && return nothing
    for name in PY_LIBRARIES
        handle = PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL)
        handle == C_NULL && continue
        symbols = fieldnames(janus_run_api_t)[2:end]
        addresses = map(s -> PL_dlsym(handle, String(s)), symbols)
        any(==(C_NULL), addresses) && return nothing
        return janus_run_api_t(base, addresses...)
    end
    return nothing
end

# ORIGINAL: the table is filled once per process; `nothing` is tried again at the next call.
const janus_run_api_cache = Ref{Union{Nothing, janus_run_api_t}}(nothing)

# ORIGINAL: difference 1.
"The table of this piece, loaded at the first call."
function janus_run_api()::Union{Nothing, janus_run_api_t}
    api = janus_run_api_cache[]
    api !== nothing && return api
    api = janus_run_load_api()
    janus_run_api_cache[] = api
    return api
end

#*******************************
#            ITERATE           *
#*******************************

# PORT: janus.c iter_state
"The state of one `py_iter/2,3`."
mutable struct iter_state
    iterator::PyObjectPtr
    next::PyObjectPtr
    uflags::UInt16
    allocated::Int                  # difference 3: index in `py_iter_states`, 0 when not there
end

# ORIGINAL: C's `memset(state, 0, sizeof(*state))`.
iter_state() = iter_state(PyObjectPtr(C_NULL), PyObjectPtr(C_NULL), UInt16(0), 0)

# ORIGINAL: difference 3.
const py_iter_states = foreign_state_pool{iter_state}()

# ORIGINAL: difference 3.
const py_iter_states_lock = ReentrantLock()

# PORT: janus.c alloc_iter_state
"Keep `state` for a redo; the index of the context of the choice point."
function alloc_iter_state(state::iter_state)::Int
    if state.allocated == 0
        lock(py_iter_states_lock) do
            i = alloc_foreign_state!(py_iter_states)
            py_iter_states.states[i] = state
            state.allocated = i
        end
    end
    return state.allocated
end

# PORT: janus.c free_iter_state
"Drop the references of `state` and give its slot back; the caller holds the GIL."
function free_iter_state(py::py_api_t, state::iter_state)::Nothing
    @ccall gc_safe = true $(py.Py_DecRef)(state.iterator::PyObjectPtr)::Cvoid
    state.iterator = PyObjectPtr(C_NULL)
    @ccall gc_safe = true $(py.Py_DecRef)(state.next::PyObjectPtr)::Cvoid
    state.next = PyObjectPtr(C_NULL)
    if state.allocated != 0
        lock(py_iter_states_lock) do
            free_foreign_state!(py_iter_states, state.allocated)
        end
        state.allocated = 0
    end
    return nothing
end

# ORIGINAL: C's `PL_foreign_context_address(handle)`, difference 3.
"The state the choice point of `handle` holds."
function _py_iter_context(handle::control_t)::iter_state
    return lock(py_iter_states_lock) do
        py_iter_states.states[PL_foreign_context_address(handle)]
    end
end

# PORT: janus.c py_iter3
# The frame stays open when the iteration ends without a solution, as upstream leaves it.
"`py_iter(+Iterator, -Result, +Options)`: enumerate the values of a Python iterator."
function py_iter3(
    ld::PL_local_data{T}, Iterator::term_t, Result::term_t, options::term_t,
    handle::control_t{T}
)::foreign_t where {T}
    held = Ref{Union{Nothing, py_gil_state}}(nothing)
    try
        return _py_iter3_held(held, ld, Iterator, Result, options, handle)
    catch e                                         # as `_py_holding_gil`
        gil_state = held[]
        gil_state === nothing || e isa ProcessEnded || py_gil_release(gil_state)
        rethrow()
    end
end

# ORIGINAL (S13JANREC): the body of `py_iter3`, which notes in `held` that it has taken the GIL.
"The body of `py_iter3`; `held` is set when the GIL is taken, which every way out gives back."
function _py_iter3_held(
    held::Ref{Union{Nothing, py_gil_state}}, ld::PL_local_data{T}, Iterator::term_t,
    Result::term_t, options::term_t, handle::control_t{T}
)::foreign_t where {T}
    rc = false
    api = janus_run_api()
    local state::iter_state
    local gil_state::py_gil_state

    ctl = PL_foreign_control(handle)
    if ctl == FRG_FIRST_CALL
        call = PL_copy_term_ref(ld, Iterator)
        iter = Ref{PyObjectPtr}(C_NULL)

        state = iter_state()
        uflags = Ref(state.uflags)
        get_conversion_options(ld, options, uflags) || return FFALSE
        state.uflags = uflags[]

        ensured = py_gil_ensure(ld)
        ensured === nothing && return FFALSE
        gil_state = ensured
        held[] = ensured
        if api === nothing
            py_gil_release(gil_state)
            return FFALSE
        end

        unchain(api.base, ld, call, iter) || @goto out
        value = py_eval(api.base, ld, iter[], call)
        value == C_NULL && @goto out

        got = @ccall gc_safe = true $(api.PyObject_GetIter)(value::PyObjectPtr)::PyObjectPtr
        state.iterator = check_error(api.base, ld, got)
        @ccall gc_safe = true $(api.base.Py_DecRef)(value::PyObjectPtr)::Cvoid
        state.iterator == C_NULL && @goto out
        state.next = @ccall gc_safe = true $(api.PyIter_Next)(
            state.iterator::PyObjectPtr
        )::PyObjectPtr
    else
        state = _py_iter_context(handle)
        ensured = py_gil_ensure(ld)
        ensured === nothing && return FFALSE
        gil_state = ensured
        held[] = ensured
        api === nothing && return FFALSE
        if ctl == FRG_CUTTED
            rc = true
            @goto out
        end
    end

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        while state.next != C_NULL
            rc = py_unify(api.base, ld, Result, state.next, state.uflags)

            @ccall gc_safe = true $(api.base.Py_DecRef)(state.next::PyObjectPtr)::Cvoid
            state.next = @ccall gc_safe = true $(api.PyIter_Next)(
                state.iterator::PyObjectPtr
            )::PyObjectPtr

            if rc
                PL_close_foreign_frame(ld, fid)

                if state.next != C_NULL
                    py_gil_release(gil_state)
                    return PL_retry_address(alloc_iter_state(state))
                end
                rc = PL_exception(ld, 0) == 0
                @goto out
            end

            if PL_exception(ld, 0) != 0
                PL_close_foreign_frame(ld, fid)
                rc = false
                @goto out
            end
            PL_rewind_foreign_frame(ld, fid)
        end
    end

    @label out
    free_iter_state(api.base, state)
    py_gil_release(gil_state)

    return rc ? FTRUE : FFALSE
end

# PORT: janus.c py_iter2
"`py_iter(+Iterator, -Result)`."
function py_iter2(
    ld::PL_local_data{T}, Iterator::term_t, Result::term_t, handle::control_t{T}
)::foreign_t where {T}
    return py_iter3(ld, Iterator, Result, term_t(0), handle)
end

#*******************************
#       GIL, RUN AND STR       *
#*******************************

# PORT: janus.c py_with_gil
"`py_with_gil(:Goal)`: run `Goal` once while holding the GIL."
function py_with_gil(ld::PL_local_data{T}, goal::term_t)::Bool where {T}
    state = py_gil_ensure(ld)
    state === nothing && return false
    return _py_holding_gil(_py_with_gil_held, state, ld, goal)
end

# ORIGINAL (S13JANREC): the part of `py_with_gil` between `py_gil_ensure` and `py_gil_release`.
"The part of `py_with_gil` that holds the GIL: `state` is given back at the end."
function _py_with_gil_held(
    state::py_gil_state, ld::PL_local_data{T}, goal::term_t
)::Bool where {T}
    rc = PL_call(_query_gd(ld), ld, goal, 0)
    py_gil_release(state)
    return rc
end

# PORT: janus.c py_gil_owner
"`py_gil_owner(-Thread)`: the thread that holds the GIL; false when none does."
function py_gil_owner(ld::PL_local_data{T}, owner::term_t)::Bool where {T}
    janus_statics.py_gil_thread != 0 &&
        return PL_unify_thread_id(ld, owner, janus_statics.py_gil_thread) == 1
    return false
end

# PORT: janus.c pyrun_options
const pyrun_options = (
    PL_option_t(:file_name, OPT_STRING),
    PL_option_t(:start, OPT_ATOM)
)

# ORIGINAL: CPython's `Py_single_input` (compile.h), a macro.
const Py_single_input = Cint(256)

# ORIGINAL: CPython's `Py_file_input` (compile.h), a macro.
const Py_file_input = Cint(257)

# ORIGINAL: CPython's `Py_eval_input` (compile.h), a macro.
const Py_eval_input = Cint(258)

# PORT: janus.c py_run
"`py_run(+Cmd, +Globals, +Locals, -Result, +Options)`: compile and evaluate Python code."
function py_run(
    ld::PL_local_data{T}, Cmd::term_t, Globals::term_t, Locals::term_t, Result::term_t,
    options::term_t
)::Bool where {T}
    cmd = PL_get_chars(
        ld, Cmd, UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    )
    cmd === nothing && return false

    file_name = "string"
    start = mk_sym(T, :file)

    values = PL_scan_options(ld, options, 0, "py_run_options", pyrun_options)
    values === nothing && return false
    name = values[1]
    name isa Vector{UInt8} && (file_name = String(copy(name)))
    given = values[2]
    given isa T && (start = given)

    start_token = if _sym_is(start, :file)
        Py_file_input
    elseif _sym_is(start, :eval)
        Py_eval_input
    elseif _sym_is(start, :single)
        Py_single_input
    else
        return atom_domain_error(ld, "py_run_start", start)
    end

    state = py_gil_ensure(ld)
    state === nothing && return false
    return _py_holding_gil(
        _py_run_held, state, ld, cmd, Globals, Locals, Result, file_name, start_token
    )
end

# ORIGINAL (S13JANREC): the part of `py_run` between `py_gil_ensure` and `py_gil_release`.
"The part of `py_run` that holds the GIL: `state` is given back at the end."
function _py_run_held(
    state::py_gil_state, ld::PL_local_data{T}, cmd::Vector{UInt8}, Globals::term_t,
    Locals::term_t, Result::term_t, file_name::String, start_token::Cint
)::Bool where {T}
    locals = Ref{PyObjectPtr}(C_NULL)
    globals = Ref{PyObjectPtr}(C_NULL)
    result = PyObjectPtr(C_NULL)
    api = janus_run_api()
    if api === nothing
        py_gil_release(state)
        return false
    end

    rc =
        py_from_prolog(api.base, ld, Globals, globals) &&
        py_from_prolog(api.base, ld, Locals, locals)
    if rc
        source = copy(cmd)
        push!(source, 0x00)
        compiled = GC.@preserve source (@ccall gc_safe = true $(api.Py_CompileStringExFlags)(
            pointer(source)::Ptr{UInt8},
            file_name::Cstring,
            start_token::Cint,
            C_NULL::Ptr{Cvoid},
            (-1)::Cint
        )::PyObjectPtr)
        code = check_error(api.base, ld, compiled)

        if code != C_NULL
            value = @ccall gc_safe = true $(api.PyEval_EvalCode)(
                code::PyObjectPtr, globals[]::PyObjectPtr, locals[]::PyObjectPtr
            )::PyObjectPtr
            result = check_error(api.base, ld, value)
        end

        @ccall gc_safe = true $(api.base.Py_DecRef)(code::PyObjectPtr)::Cvoid

        if result != C_NULL
            rc = py_unify(api.base, ld, Result, result, UInt16(0))
        else
            rc = false
        end
    end

    @ccall gc_safe = true $(api.base.Py_DecRef)(result::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(api.base.Py_DecRef)(locals[]::PyObjectPtr)::Cvoid
    @ccall gc_safe = true $(api.base.Py_DecRef)(globals[]::PyObjectPtr)::Cvoid
    py_gil_release(state)

    return rc
end

# PORT: janus.c py_str
"`py_str(+Object, -String)`: Python's `str()` of an object."
function py_str(ld::PL_local_data{T}, t::term_t, str::term_t)::Bool where {T}
    state = py_gil_ensure(ld)
    state === nothing && return false
    return _py_holding_gil(_py_str_held, state, ld, t, str)
end

# ORIGINAL (S13JANREC): the part of `py_str` between `py_gil_ensure` and `py_gil_release`.
"The part of `py_str` that holds the GIL: `state` is given back at the end."
function _py_str_held(
    state::py_gil_state, ld::PL_local_data{T}, t::term_t, str::term_t
)::Bool where {T}
    obj = Ref{PyObjectPtr}(C_NULL)
    api = janus_run_api()
    if api === nothing
        py_gil_release(state)
        return false
    end
    rc = py_from_prolog(api.base, ld, t, obj)
    if rc
        text = @ccall gc_safe = true $(api.PyObject_Str)(obj[]::PyObjectPtr)::PyObjectPtr
        s = check_error(api.base, ld, text)
        @ccall gc_safe = true $(api.base.Py_DecRef)(obj[]::PyObjectPtr)::Cvoid

        if s != C_NULL
            rc = py_unify(api.base, ld, str, s, PYU_STRING)
            @ccall gc_safe = true $(api.base.Py_DecRef)(s::PyObjectPtr)::Cvoid
        else
            rc = false
        end
    end
    py_gil_release(state)

    return rc
end

# PORT: janus.c py_free
"`py_free(+Object)`: release the reference a `py` blob holds now."
function py_free(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    blob = PL_get_blob(ld, t)
    if blob !== nothing
        _, size, type = blob
        if type === PY_OBJECT
            size == 0 &&
                return PL_existence_error(ld, "py_object", t)
            _, symbol, _ = _deref_loc(ld, -(t + 1))
            return PL_free_blob(ld, symbol)
        end
    end

    return PL_type_error(ld, "py_object", t)
end

# PORT: janus.c py_is_object
"`py_is_object(@Term)`: `Term` is a live Python object reference."
function py_is_object(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    state = py_gil_ensure(ld)
    state === nothing && return false
    api = janus_run_api()
    if api === nothing
        py_gil_release(state)
        return false
    end

    obj = get_py_obj(api.base, ld, t, false)
    rc = obj != C_NULL
    @ccall gc_safe = true $(api.base.Py_DecRef)(obj::PyObjectPtr)::Cvoid
    py_gil_release(state)

    return rc
end

#*******************************
#        GIL MANAGEMENT        *
#*******************************

# PORT: janus.c py_state_t
"The saved thread state of the initialising thread and how often it holds the GIL."
mutable struct py_state_t
    state::Ptr{Cvoid}                   # PyThreadState*
    nested::Int
end

# PORT: janus.c py_state
const py_state = py_state_t(C_NULL, 0)

# PORT: janus.c py_yield_first
"Give up the GIL that `Py_Initialize` left with this thread."
function py_yield_first(py::py_api_t)::Nothing
    api = janus_run_api()
    api === nothing && return nothing
    py_state.state = ccall(api.PyEval_SaveThread, Ptr{Cvoid}, ())
    py_state.nested = 0
    return nothing
end

# PORT: janus.c py_yield
"Release one level of the GIL."
function py_yield(py::py_api_t, state::py_gil_state)::Nothing
    api = janus_run_api()
    api === nothing && return nothing
    py_state.nested -= 1
    if py_state.nested == 0
        janus_statics.debuglevel >= 1 && Core.print(Core.stderr, "Yielding ...")
        py_state.state = ccall(api.PyEval_SaveThread, Ptr{Cvoid}, ())
        janus_statics.debuglevel >= 1 && Core.print(Core.stderr, "ok\n")
    else
        @ccall gc_safe = true $(api.PyGILState_Release)(state.gil::Cint)::Cvoid
    end
    return nothing
end

# PORT: janus.c py_resume
# Both calls wait for the GIL, so both are `gc_safe` (difference 5 of janus_init.jl).
"Take the GIL on the initialising thread; the state for `py_gil_release`."
function py_resume(py::py_api_t, state::py_gil_state)::py_gil_state
    api = janus_run_api()
    api === nothing && return state
    if py_state.state != C_NULL
        janus_statics.debuglevel >= 1 && Core.print(Core.stderr, "Un yielding ...")
        @ccall gc_safe = true $(api.PyEval_RestoreThread)(py_state.state::Ptr{Cvoid})::Cvoid
        janus_statics.debuglevel >= 1 && Core.print(Core.stderr, "ok\n")
        py_state.state = C_NULL
    else
        gil = @ccall gc_safe = true $(api.PyGILState_Ensure)()::Cint
        state = py_gil_state(gil, state.use_gil)
    end
    py_state.nested += 1
    return state
end

# Ideally this would shut down Python such that it can be started again, but that requires getting rid of all Python
# object references. These exist both in static variables of this module and in Prolog atoms. So, for now this is just
# a cleanup after the Prolog cleanup.

# ORIGINAL: the C's process ends after `py_finalize`, so its static `PyObject *` variables are never read again. Here a
# second database of the same process can start Python anew, and an object of the ended interpreter must not be used.
"Forget every Python object this package holds in a process-wide variable, without touching the objects."
function _py_forget_objects!()::Nothing
    enum_constructor[] = PyObjectPtr(C_NULL)            # janus.c:628
    _func_Fraction_cache[] = PyObjectPtr(C_NULL)        # janus.c:659
    _py_hex_cache[] = PyObjectPtr(C_NULL)               # janus.c:741
    py_term_constructor_cache[] = PyObjectPtr(C_NULL)   # janus.c:1674
    mod_janus_cache[] = PyObjectPtr(C_NULL)             # mod_swipl.c:37
    swipl_apply_once_empty[] = PyObjectPtr(C_NULL)      # mod_swipl.c:265
    lock(janus_statics.delayed_lock) do
        empty!(janus_statics.delayed)
    end
    empty!(janus_statics.py_module_table)               # py_free_hashmap
    return nothing
end

# PORT: janus.c py_finalize
"`py_finalize/0`: finalise the Python interpreter."
function py_finalize()::Bool
    api = janus_run_api()
    api === nothing && return true
    if janus_statics.py_initialize_done && !janus_statics.py_finalizing
        janus_statics.py_finalizing = true
        if py_state.state != C_NULL
            @ccall gc_safe = true $(api.PyEval_RestoreThread)(
                py_state.state::Ptr{Cvoid}
            )::Cvoid
            py_state.state = C_NULL
        end
        py_state.nested = 0

        @ccall gc_safe = true $(api.base.Py_DecRef)(enum_constructor[]::PyObjectPtr)::Cvoid
        enum_constructor[] = PyObjectPtr(C_NULL)
        @ccall gc_safe = true $(api.Py_FinalizeEx)()::Cint
        _py_forget_objects!()
        py_thread[] = 0

        janus_statics.py_initialize_done = false
        janus_statics.py_finalizing = false
    end

    return true
end

#*******************************
#           REGISTER           *
#*******************************

# ORIGINAL: the foreign interface of each predicate (the arguments from `PL__t0`, a `foreign_t` result).
function pl_py_initialize__va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_initialize_(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_finalize_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_finalize() ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_import__va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_import(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_call1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_call1(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_call2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_call2(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_call3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_call3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_iter2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_iter2(ld, PL__t0, PL__t0 + 1, PL__ctx)
end

# ORIGINAL: as above.
function pl_py_iter3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_iter3(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__ctx)
end

# ORIGINAL: as above.
function pl_py_setattr_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_setattr(ld, PL__t0, PL__t0 + 1, PL__t0 + 2) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_run_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ok = py_run(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4)
    return ok ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_free_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_free(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_is_object_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_is_object(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_with_gil_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_with_gil(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_gil_owner_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_gil_owner(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_str_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_str(ld, PL__t0, PL__t0 + 1) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_debug_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_debug(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: as above.
function pl_py_update_module_cache_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return py_update_module_cache(ld, PL__t0) ? FTRUE : FFALSE
end

# ORIGINAL: C's `NDET` with the flag of the foreign interface above.
const PY_FA_NDET_VARARGS = PL_FA_NONDETERMINISTIC | PL_FA_VARARGS

# ORIGINAL: the `REGISTER` lines of `install_janus`, in their order (all in the module `janus`).
"janus.c's registration table."
const janus_extension = (
    PL_extension("py_initialize_", 3, pl_py_initialize__va, PL_FA_VARARGS),
    PL_extension("py_finalize", 0, pl_py_finalize_va, PL_FA_VARARGS),
    PL_extension("py_import_", 2, pl_py_import__va, PL_FA_VARARGS),
    PL_extension("py_call", 1, pl_py_call1_va, PL_FA_VARARGS),
    PL_extension("py_call", 2, pl_py_call2_va, PL_FA_VARARGS),
    PL_extension("py_call", 3, pl_py_call3_va, PL_FA_VARARGS),
    PL_extension("py_iter", 2, pl_py_iter2_va, PY_FA_NDET_VARARGS),
    PL_extension("py_iter", 3, pl_py_iter3_va, PY_FA_NDET_VARARGS),
    PL_extension("py_setattr", 3, pl_py_setattr_va, PL_FA_VARARGS),
    PL_extension("py_run", 5, pl_py_run_va, PL_FA_VARARGS),
    PL_extension("py_free", 1, pl_py_free_va, PL_FA_VARARGS),
    PL_extension("py_is_object", 1, pl_py_is_object_va, PL_FA_VARARGS),
    PL_extension("py_with_gil", 1, pl_py_with_gil_va, PY_FA_NDET_VARARGS),
    PL_extension("py_gil_owner", 1, pl_py_gil_owner_va, PL_FA_VARARGS),
    PL_extension("py_str", 2, pl_py_str_va, PL_FA_VARARGS),
    PL_extension("py_debug", 1, pl_py_debug_va, PL_FA_VARARGS),
    PL_extension("py_update_module_cache", 1, pl_py_update_module_cache_va, PL_FA_VARARGS)
)

# PORT: janus.c install_janus
# DIVERGES: binds each predicate into `m` at `_EXT_JANUS_FIRST + k` (src/pl-ext.jl); difference 4.
"Register the blob type, the predicates of janus.c in the module `m` and the Python module `_swipl`."
function install_janus(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    PL_register_blob_type(ld.atoms, PY_OBJECT)

    for (k, e) in enumerate(janus_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_JANUS_FIRST + k, e.flags
        )
    end

    if !janus_statics.py_module_initialize_done
        api = janus_run_api()
        swipl = mod_swipl_module_load_api()
        if api !== nothing && swipl !== nothing
            init = mod_swipl_module_inittab(swipl, ld)
            ccall(
                api.PyImport_AppendInittab, Cint, (Cstring, Ptr{Cvoid}), "_swipl", init
            ) ==
            -1 && _qlf_Sdprintf!(ld, "Failed to add module swipl to Python")
        end
    end
    return nothing
end

# PORT: janus.c uninstall_janus
# Difference 4.
"Forget the imported modules."
function uninstall_janus()::Nothing
    empty!(janus_statics.py_module_table)           # py_free_hashmap
    return nothing
end
