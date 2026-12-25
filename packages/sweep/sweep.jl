# UPSTREAM: swipl-devel packages/sweep/sweep.c @ 4e1c7c975f4d
# CLASS: code
# COPYRIGHT: Copyright (c)  2022-2024, SWI-Prolog Solutions b.v.
#
# S13SWEEP: the Emacs dynamic module that embeds Prolog. The Emacs side is `emacs_env` (emacs-module.h), a table of C
# function pointers: we call them with `ccall` by slot, and what we give Emacs is an `@cfunction`.
# The differences from upstream, cited by number below:
# (1) no shared library is built: Emacs finds `emacs_module_init` by name in `sweep-module`, which Julia code cannot
#     offer. The function is here, for a host that holds a `struct emacs_runtime *`.
# (2) a C function pointer of Julia code has no `LD`: every entry reads the engine from `sweep_state`, catches what is
#     thrown (nothing may unwind into the caller) and answers NULL after `ethrow`.
# (3) `struct sweep_env` and the stack of them are Julia objects: no `malloc` can fail.
# (4) the database is made by `PL_initialise!(DefaultTerm, argv)`; `PL_action` and `PL_register_foreign` need it and
#     run after that, not before. The three predicates have rows in the dispatch table (src/pl-ext.jl).
# (5) a C string ends at its first 0; the bytes are cut there.
# NOT RUN: Emacs is not installed here; test/library/test_s13sweep_swipl.jl drives the functions with a fake
# `emacs_env`.

# ORIGINAL (S13SWEEP): <emacs-module.h> `emacs_value` and `emacs_env *`, both opaque here.
const emacs_value = Ptr{Cvoid}
const emacs_env_t = Ptr{Cvoid}

# ORIGINAL (S13SWEEP): <emacs-module.h> `struct emacs_env_28`: the slot (0-based) of each member used.
const emacs_env_slot = (
    non_local_exit_signal=7, make_function=9, funcall=10, intern=11, type_of=12,
    is_not_nil=13, eq=14, extract_integer=15, make_integer=16, extract_float=17,
    make_float=18, copy_string_contents=19, make_string=20, open_channel=37)

# ORIGINAL (S13SWEEP): <emacs-module.h> `struct emacs_runtime`: `size`, `private_members`, `get_environment`.
const emacs_runtime_get_environment_slot = 2

# ORIGINAL (S13SWEEP): <emacs-module.h> `emacs_variadic_function`.
const emacs_variadic_function = -2

# ORIGINAL (S13SWEEP): the function pointer in slot `slot` of the table `table`.
_emacs_fn(table::Ptr{Cvoid}, slot::Int)::Ptr{Cvoid} =
    unsafe_load(Ptr{Ptr{Cvoid}}(table), slot + 1)

# ORIGINAL (S13SWEEP): `env->intern (env, name)`.
_em_intern(env::emacs_env_t, name::String)::emacs_value =
    ccall(_emacs_fn(env, emacs_env_slot.intern), emacs_value, (emacs_env_t, Cstring), env,
        name)

# ORIGINAL (S13SWEEP): `env->funcall (env, func, nargs, args)`.
_em_funcall(env::emacs_env_t, func::emacs_value, args::Vector{emacs_value})::emacs_value =
    ccall(_emacs_fn(env, emacs_env_slot.funcall), emacs_value,
        (emacs_env_t, emacs_value, Int, Ptr{emacs_value}), env, func, length(args), args)

# ORIGINAL (S13SWEEP): `env->make_string (env, str, len)`.
_em_make_string(env::emacs_env_t, s::Union{String, Vector{UInt8}}, len::Int)::emacs_value =
    ccall(_emacs_fn(env, emacs_env_slot.make_string), emacs_value,
        (emacs_env_t, Ptr{UInt8}, Int), env, s, len)

# ORIGINAL (S13SWEEP): `env->is_not_nil (env, v)`.
_em_is_not_nil(env::emacs_env_t, v::emacs_value)::Bool =
    ccall(
        _emacs_fn(env, emacs_env_slot.is_not_nil), Bool, (emacs_env_t, emacs_value), env, v
    )

# ORIGINAL (S13SWEEP): `struct sweep_env` (difference (3)).
mutable struct sweep_env
    output_term::term_t
    current_env::emacs_env_t
    next::Union{Nothing, sweep_env}
end

# ORIGINAL (S13SWEEP): the statics `env_stack` and `sweep_thread_id`, and the engine (difference (2)).
# PORT: sweep.c env_stack as sweep_state_t
mutable struct sweep_state_t
    env_stack::Union{Nothing, sweep_env}
    sweep_thread_id::Int
    ld::Union{Nothing, AbstractLocalData}
end

# PORT: sweep.c sweep_thread_id as sweep_state
const sweep_state = sweep_state_t(nothing, -1, nothing)

# PORT: sweep.c sweep_env_push
# DIVERGES: (3)
function sweep_env_push()::Int
    sweep_state.env_stack = sweep_env(0, C_NULL, sweep_state.env_stack)
    return 0
end

# PORT: sweep.c sweep_env_pop
# DIVERGES: (3)
function sweep_env_pop()::Int
    r = -1
    e = sweep_state.env_stack
    if e !== nothing
        sweep_state.env_stack = e.next
        r = 0
    end
    return r
end

# PORT: sweep.c ethrow
function ethrow(env::emacs_env_t, message::String)::Nothing
    str = _em_make_string(env, message, ncodeunits(message))
    arg = _em_funcall(env, _em_intern(env, "list"), emacs_value[str])
    ccall(_emacs_fn(env, emacs_env_slot.non_local_exit_signal), Cvoid,
        (emacs_env_t, emacs_value, emacs_value), env, _em_intern(env, "error"), arg)
    return nothing
end

# PORT: sweep.c estring_to_cstring
# DIVERGES: (3); the buffer is a vector of `len` bytes, its final 0 included (its length is `*len_p`).
function estring_to_cstring(
    eenv::emacs_env_t, estring::emacs_value
)::Union{Nothing, Vector{UInt8}}
    copy_string_contents = _emacs_fn(eenv, emacs_env_slot.copy_string_contents)
    len = Ref{Int}(0)
    if !ccall(copy_string_contents, Bool,
        (emacs_env_t, emacs_value, Ptr{UInt8}, Ref{Int}), eenv, estring, C_NULL, len)
        ethrow(eenv, "Failed to get string length")
        return nothing
    end
    buf = zeros(UInt8, len[])
    if !ccall(copy_string_contents, Bool,
        (emacs_env_t, emacs_value, Ptr{UInt8}, Ref{Int}), eenv, estring, buf, len)
        ethrow(eenv, "Failed to copy string contents")
        return nothing
    end
    return buf
end

# ORIGINAL (S13SWEEP): difference (5).
function _sweep_cstr(buf::Vector{UInt8})::String
    z = findfirst(==(0x00), buf)
    return String(buf[1:(z === nothing ? length(buf) : z - 1)])
end

# PORT: sweep.c estring_to_pstring
function estring_to_pstring(
    ld::PL_local_data{T}, eenv::emacs_env_t, estring::emacs_value, t::term_t
)::Int where {T}
    buf = estring_to_cstring(eenv, estring)
    buf === nothing && return -1
    return Int(PL_put_chars(ld, t, Int(PL_STRING | REP_UTF8), length(buf) - 1, buf))
end

# PORT: sweep.c econs
econs(env::emacs_env_t, car::emacs_value, cdr::emacs_value)::emacs_value =
    _em_funcall(env, _em_intern(env, "cons"), emacs_value[car, cdr])

# PORT: sweep.c ecar
ecar(env::emacs_env_t, cons::emacs_value)::emacs_value =
    _em_funcall(env, _em_intern(env, "car"), emacs_value[cons])

# PORT: sweep.c ecdr
ecdr(env::emacs_env_t, cons::emacs_value)::emacs_value =
    _em_funcall(env, _em_intern(env, "cdr"), emacs_value[cons])

# PORT: sweep.c enil
enil(env::emacs_env_t)::emacs_value = _em_intern(env, "nil")

# PORT: sweep.c et
et(env::emacs_env_t)::emacs_value = _em_intern(env, "t")

# PORT: sweep.c term_to_value_list
function term_to_value_list(
    ld::PL_local_data{T}, eenv::emacs_env_t, l::term_t
)::emacs_value where {T}
    ph = PL_new_term_ref(ld)
    pt = PL_new_term_ref(ld)
    PL_get_list(ld, l, ph, pt) || return C_NULL
    car = term_to_value(ld, eenv, ph)
    cdr = term_to_value(ld, eenv, pt)
    return econs(eenv, car, cdr)
end

# PORT: sweep.c term_to_value_integer
function term_to_value_integer(
    ld::PL_local_data{T}, eenv::emacs_env_t, t::term_t
)::emacs_value where {T}
    l = PL_get_int64_api(ld, t)
    l === nothing && return C_NULL
    return ccall(_emacs_fn(eenv, emacs_env_slot.make_integer), emacs_value,
        (emacs_env_t, Int64), eenv, l)
end

# PORT: sweep.c term_to_value_float
function term_to_value_float(
    ld::PL_local_data{T}, eenv::emacs_env_t, t::term_t
)::emacs_value where {T}
    l = PL_get_float(ld, t)
    l === nothing && return C_NULL
    return ccall(_emacs_fn(eenv, emacs_env_slot.make_float), emacs_value,
        (emacs_env_t, Cdouble), eenv, l)
end

# PORT: sweep.c term_to_value_string
function term_to_value_string(
    ld::PL_local_data{T}, eenv::emacs_env_t, t::term_t
)::emacs_value where {T}
    s = PL_get_nchars(ld, t, UInt32(CVT_STRING | REP_UTF8 | CVT_EXCEPTION))
    s === nothing && return C_NULL
    len, string = s
    return _em_make_string(eenv, string, len)
end

# PORT: sweep.c term_to_value_atom
function term_to_value_atom(
    ld::PL_local_data{T}, eenv::emacs_env_t, t::term_t
)::emacs_value where {T}
    a = PL_get_nchars(ld, t, UInt32(CVT_ATOM | REP_UTF8 | CVT_EXCEPTION))
    a === nothing && return C_NULL
    len, string = a
    s = _em_make_string(eenv, string, len)
    return econs(eenv, _em_intern(eenv, "atom"), s)
end

# PORT: sweep.c term_to_value_variable
term_to_value_variable(env::emacs_env_t)::emacs_value = _em_intern(env, "variable")

# PORT: sweep.c term_to_value_dict
term_to_value_dict(env::emacs_env_t)::emacs_value = _em_intern(env, "dict")

# PORT: sweep.c term_to_value_blob
term_to_value_blob(env::emacs_env_t)::emacs_value = _em_intern(env, "blob")

# PORT: sweep.c term_to_value_compound
# DIVERGES: (3); where `PL_atom_nchars` gives no text for the name an error is signalled.
function term_to_value_compound(
    ld::PL_local_data{T}, env::emacs_env_t, t::term_t
)::emacs_value where {T}
    arg = PL_new_term_ref(ld)
    na = PL_get_compound_name_arity(ld, t)
    if na === nothing
        ethrow(env, "Not a compound")
        return C_NULL
    end
    name, arity = na
    chars = PL_atom_nchars(ld, name)
    if chars === nothing
        ethrow(env, "Not a compound")
        return C_NULL
    end
    len, bytes = chars
    vals = fill(emacs_value(C_NULL), arity + 1)
    vals[1] = _em_make_string(env, bytes, len)
    for n in 1:arity
        if !PL_get_arg(ld, n, t, arg)
            ethrow(env, "get_arg falied")
            return C_NULL
        end
        vals[n + 1] = term_to_value(ld, env, arg)
    end
    return econs(env, _em_intern(env, "compound"),
        _em_funcall(env, _em_intern(env, "list"), vals))
end

# PORT: sweep.c term_to_value
function term_to_value(
    ld::PL_local_data{T}, env::emacs_env_t, t::term_t
)::emacs_value where {T}
    type = PL_term_type(ld, t)
    type == PL_VARIABLE && return term_to_value_variable(env)
    type == PL_ATOM && return term_to_value_atom(ld, env, t)
    type == PL_STRING && return term_to_value_string(ld, env, t)
    type == PL_NIL && return enil(env)
    type == PL_LIST_PAIR && return term_to_value_list(ld, env, t)
    type == PL_INTEGER && return term_to_value_integer(ld, env, t)
    type == PL_TERM && return term_to_value_compound(ld, env, t)
    type == PL_DICT && return term_to_value_dict(env)
    type == PL_BLOB && return term_to_value_blob(env)
    type == PL_FLOAT && return term_to_value_float(ld, env, t)
    return _em_intern(env, "unconvertable")
end

# PORT: sweep.c value_to_term_string
value_to_term_string(
    ld::PL_local_data{T}, env::emacs_env_t, v::emacs_value, t::term_t
) where {T} = estring_to_pstring(ld, env, v, t)::Int

# PORT: sweep.c value_to_term_integer
function value_to_term_integer(
    ld::PL_local_data{T}, env::emacs_env_t, v::emacs_value, t::term_t
)::Int where {T}
    l = ccall(_emacs_fn(env, emacs_env_slot.extract_integer), Int64,
        (emacs_env_t, emacs_value), env, v)
    return Int(PL_put_int64_api(ld, t, Int(l)))
end

# PORT: sweep.c value_to_term_float
function value_to_term_float(
    ld::PL_local_data{T}, env::emacs_env_t, v::emacs_value, t::term_t
)::Int where {T}
    l = ccall(_emacs_fn(env, emacs_env_slot.extract_float), Cdouble,
        (emacs_env_t, emacs_value), env, v)
    return Int(PL_put_float(ld, t, l))
end

# PORT: sweep.c value_to_term_list
function value_to_term_list(
    ld::PL_local_data{T}, env::emacs_env_t, v::emacs_value, t::term_t
)::Int where {T}
    head = PL_new_term_ref(ld)
    tail = PL_new_term_ref(ld)
    car = ecar(env, v)
    cdr = ecdr(env, v)
    r = value_to_term(ld, env, car, head)
    r < 0 && return r
    r = value_to_term(ld, env, cdr, tail)
    r < 0 && return r
    return Int(PL_cons_list(ld, t, head, tail))
end

# PORT: sweep.c value_to_term
function value_to_term(
    ld::PL_local_data{T}, env::emacs_env_t, v::emacs_value, t::term_t
)::Int where {T}
    vt = ccall(_emacs_fn(env, emacs_env_slot.type_of), emacs_value,
        (emacs_env_t, emacs_value), env, v)
    _em_is_not_nil(env, v) || return Int(PL_put_nil(ld, t))
    eq = _emacs_fn(env, emacs_env_slot.eq)
    is =
        (name::String) -> ccall(eq, Bool, (emacs_env_t, emacs_value, emacs_value),
            env, vt, _em_intern(env, name))
    is("string") && return value_to_term_string(ld, env, v, t)
    is("integer") && return value_to_term_integer(ld, env, v, t)
    is("cons") && return value_to_term_list(ld, env, v, t)
    is("float") && return value_to_term_float(ld, env, v, t)
    return -1
end

# PORT: sweep.c sweep_close_query
function sweep_close_query(ld::PL_local_data{T}, env::emacs_env_t)::emacs_value where {T}
    d = PL_current_query(ld)
    if d == 0 || sweep_env_pop() < 0
        ethrow(env, "No current query")
        return C_NULL
    end
    PL_close_query(ld, d) == 0 && return term_to_value(ld, env, PL_exception(ld, d))
    return et(env)
end

# PORT: sweep.c sweep_cut_query
function sweep_cut_query(ld::PL_local_data{T}, env::emacs_env_t)::emacs_value where {T}
    d = PL_current_query(ld)
    if d == 0 || sweep_env_pop() < 0
        ethrow(env, "No current query")
        return C_NULL
    end
    PL_cut_query(ld, d) == 0 && return term_to_value(ld, env, PL_exception(ld, d))
    return et(env)
end

# PORT: sweep.c sweep_open_channel
function sweep_open_channel(
    env::emacs_env_t, nargs::Int, args::Ptr{emacs_value}
)::emacs_value
    nargs == 1 || return enil(env)
    fd = ccall(_emacs_fn(env, emacs_env_slot.open_channel), Cint,
        (emacs_env_t, emacs_value), env, unsafe_load(args, 1))
    return ccall(_emacs_fn(env, emacs_env_slot.make_integer), emacs_value,
        (emacs_env_t, Int64), env, fd)
end

# PORT: sweep.c sweep_next_solution
function sweep_next_solution(
    ld::PL_local_data{T}, env::emacs_env_t
)::emacs_value where {T}
    d = PL_current_query(ld)
    e = sweep_state.env_stack
    if d == 0 || e === nothing
        ethrow(env, "No current query")
        return C_NULL
    end
    e.current_env = env
    rc = PL_next_solution(_query_gd(ld), ld, d)
    if rc == PL_S_EXCEPTION
        return econs(env, _em_intern(env, "exception"),
            term_to_value(ld, env, PL_exception(ld, d)))
    elseif rc == PL_S_FALSE
        return enil(env)
    elseif rc == PL_S_TRUE
        return econs(env, et(env), term_to_value(ld, env, e.output_term))
    elseif rc == PL_S_LAST
        return econs(env, _em_intern(env, "!"), term_to_value(ld, env, e.output_term))
    end
    return C_NULL
end

# PORT: sweep.c sweep_open_query
# DIVERGES: (3), (5)
function sweep_open_query(
    ld::PL_local_data{T}, env::emacs_env_t, nargs::Int, args::Ptr{emacs_value}
)::emacs_value where {T}
    a = PL_new_term_refs(ld, 2)
    r = enil(env)
    s = nargs == 4 ? enil(env) : unsafe_load(args, 5)

    c = estring_to_cstring(env, unsafe_load(args, 1))
    c === nothing && return r
    n = PL_new_module(ld, PL_new_atom(ld, c))
    m = estring_to_cstring(env, unsafe_load(args, 2))
    m === nothing && return r
    f = estring_to_cstring(env, unsafe_load(args, 3))
    f === nothing && return r
    p = PL_predicate(ld, _sweep_cstr(f), 2, _sweep_cstr(m))
    reverse = _em_is_not_nil(env, s)
    value_to_term(ld, env, unsafe_load(args, 4), a + (reverse ? 1 : 0)) < 0 && return r
    sweep_env_push() < 0 && return r

    PL_open_query(_query_gd(ld), ld, n,
        PL_Q_NODEBUG | PL_Q_EXT_STATUS | PL_Q_CATCH_EXCEPTION, p, a)
    (sweep_state.env_stack::sweep_env).output_term = a + (reverse ? 0 : 1)
    return et(env)
end

# PORT: sweep.c sweep_fd_open
function sweep_fd_open(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    f = PL__t0
    o = PL__t0 + 1
    fd = PL_get_integer(ld, f)
    fd === nothing && return FFALSE
    w = Sfdopen(fd, "w")[1]
    w === nothing && return FFALSE
    return PL_unify_stream(ld, o, w) ? FTRUE : FFALSE
end

# PORT: sweep.c sweep_funcall0
function sweep_funcall0(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    f = PL__t0
    v = PL__t0 + 1
    n = PL_new_term_ref(ld)
    e = sweep_state.env_stack
    if PL_thread_self(ld) != sweep_state.sweep_thread_id || e === nothing
        PL_permission_error(ld, "sweep_funcall", "elisp_environment", f)
        return FFALSE
    end
    env = e.current_env
    s = PL_get_nchars(ld, f, UInt32(CVT_STRING | REP_UTF8 | CVT_EXCEPTION))
    if s !== nothing
        r = _em_funcall(env, _em_intern(env, _sweep_cstr(s[2])), emacs_value[])
        value_to_term(ld, env, r, n) >= 0 && PL_unify(ld, n, v) && return FTRUE
    end
    return FFALSE
end

# PORT: sweep.c sweep_funcall1
function sweep_funcall1(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    f = PL__t0
    a = PL__t0 + 1
    v = PL__t0 + 2
    n = PL_new_term_ref(ld)
    frame = sweep_state.env_stack
    if PL_thread_self(ld) != sweep_state.sweep_thread_id || frame === nothing
        PL_permission_error(ld, "sweep_funcall", "elisp_environment", f)
        return FFALSE
    end
    env = frame.current_env
    s = PL_get_nchars(ld, f, UInt32(CVT_STRING | REP_UTF8 | CVT_EXCEPTION))
    if s !== nothing
        e = term_to_value(ld, env, a)
        if e != C_NULL
            r = _em_funcall(env, _em_intern(env, _sweep_cstr(s[2])), emacs_value[e])
            value_to_term(ld, env, r, n) >= 0 && PL_unify(ld, n, v) && return FTRUE
        end
    end
    return FFALSE
end

# ORIGINAL (S13SWEEP): the three rows `sweep_initialize` registers with `PL_register_foreign` (difference (4)).
const sweep_extension = (
    PL_extension("sweep_funcall", 3, sweep_funcall1, PL_FA_VARARGS),
    PL_extension("sweep_funcall", 2, sweep_funcall0, PL_FA_VARARGS),
    PL_extension("sweep_fd_open", 2, sweep_fd_open, PL_FA_VARARGS)
)

# PORT: sweep.c sweep_initialize
# DIVERGES: (3), (4)
function sweep_initialize(
    env::emacs_env_t, nargs::Int, args::Ptr{emacs_value}
)::emacs_value
    argv = String[]
    for i in 1:nargs
        arg = estring_to_cstring(env, unsafe_load(args, i))
        arg === nothing && return C_NULL
        push!(argv, _sweep_cstr(arg))
    end
    gd, ld, r = PL_initialise!(DefaultTerm, argv)
    if r
        if PL_version_info(Int(PL_VERSION_SYSTEM < 80516)) != 0
            PL_action(gd, ld, PL_GMP_SET_ALLOC_FUNCTIONS, false)
        end
        for (k, e) in enumerate(sweep_extension)
            PL_register_foreign(
                gd, ld, e.predicate_name, Int(e.arity), _EXT_SWEEP_FIRST + k, e.flags)
        end
        sweep_state.ld = ld
        sweep_state.sweep_thread_id = PL_thread_self(ld)
    end
    return _em_intern(env, r ? "t" : "nil")
end

# PORT: sweep.c sweep_is_initialized
function sweep_is_initialized(env::emacs_env_t)::emacs_value
    ld = sweep_state.ld
    ld === nothing && return enil(env)
    return Base.invokelatest(_sweep_is_initialized, ld)::Bool ? et(env) : enil(env)
end

# ORIGINAL (S13SWEEP): function barrier, `PL_is_initialised(NULL, NULL)` of the database of `ld`.
_sweep_is_initialized(ld::PL_local_data{T}) where {T} = PL_is_initialised(_query_gd(ld))[1]

# PORT: sweep.c sweep_cleanup
function sweep_cleanup(env::emacs_env_t)::emacs_value
    ld = sweep_state.ld
    ok = ld !== nothing && Base.invokelatest(_sweep_cleanup, ld)::Bool
    ok && (sweep_state.ld = nothing)
    return _em_intern(env, ok ? "t" : "nil")
end

# ORIGINAL (S13SWEEP): function barrier, `PL_cleanup(PL_CLEANUP_SUCCESS)`.
_sweep_cleanup(ld::PL_local_data{T}) where {T} =
    PL_cleanup(_query_gd(ld), ld, PL_CLEANUP_SUCCESS) != 0

# PORT: sweep.c provide
function provide(env::emacs_env_t, feature::String)::Nothing
    Qfeat = _em_intern(env, feature)
    Qprovide = _em_intern(env, "provide")
    _em_funcall(env, Qprovide, emacs_value[Qfeat])
    return nothing
end

#                    ******************************
#                    *     THE C ENTRY POINTS     *
#                    ******************************

# ORIGINAL (S13SWEEP): difference (2). Run `f()` for an entry; NULL with an Emacs error when it throws.
function _sweep_guard(f::F, env::emacs_env_t)::emacs_value where {F}
    try
        return f()::emacs_value
    catch err
        ethrow(env, Base.invokelatest(sprint, showerror, err)::String)
        return C_NULL
    end
end

# ORIGINAL (S13SWEEP): as above, for an entry that needs the engine.
# The call is dynamic: the field has no term type, and inference would go through the whole kernel a second time without it.
function _sweep_entry(f::F, env::emacs_env_t)::emacs_value where {F}
    return _sweep_guard(env) do
        ld = sweep_state.ld
        if ld === nothing
            ethrow(env, "Prolog is not initialized")
            return emacs_value(C_NULL)
        end
        return Base.invokelatest(f, ld)::emacs_value
    end
end

# ORIGINAL (S13SWEEP): the `emacs_function`s `sweep_emacs_module_init` hands to Emacs.
_sweep_initialize_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_guard(() -> sweep_initialize(env, nargs, args), env)
_sweep_is_initialized_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_guard(() -> sweep_is_initialized(env), env)
_sweep_open_query_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_entry(ld -> sweep_open_query(ld, env, nargs, args), env)
_sweep_next_solution_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_entry(ld -> sweep_next_solution(ld, env), env)
_sweep_cut_query_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_entry(ld -> sweep_cut_query(ld, env), env)
_sweep_close_query_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_entry(ld -> sweep_close_query(ld, env), env)
_sweep_cleanup_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_guard(() -> sweep_cleanup(env), env)
_sweep_open_channel_entry(env::emacs_env_t, nargs::Int, args::Ptr{emacs_value},
    data::Ptr{Cvoid})::emacs_value =
    _sweep_guard(() -> sweep_open_channel(env, nargs, args), env)

# ORIGINAL (S13SWEEP): `env->make_function` and `defalias` of the result to `name`, as `sweep_emacs_module_init` does.
function _sweep_defalias(
    env::emacs_env_t, name::String, min_arity::Int, max_arity::Int, func::Ptr{Cvoid},
    docstring::String
)::Nothing
    symbol = _em_intern(env, name)
    fn = ccall(_emacs_fn(env, emacs_env_slot.make_function), emacs_value,
        (emacs_env_t, Int, Int, Ptr{Cvoid}, Cstring, Ptr{Cvoid}),
        env, min_arity, max_arity, func, docstring, C_NULL)
    _em_funcall(env, _em_intern(env, "defalias"), emacs_value[symbol, fn])
    return nothing
end

# PORT: sweep.c emacs_module_init as sweep_emacs_module_init
# DIVERGES: (1); renamed, `emacs_module_init` is the one of pl-init.c (src/pl-init.jl)
function sweep_emacs_module_init(runtime::Ptr{Cvoid})::Cint
    env = ccall(_emacs_fn(runtime, emacs_runtime_get_environment_slot), emacs_env_t,
        (Ptr{Cvoid},), runtime)

    _sweep_defalias(env, "sweeprolog-initialize", 1, emacs_variadic_function,
        @cfunction(_sweep_initialize_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        """
        Initialize Prolog.
        ARG1 is passed as argv[0] to `PL_initialise()', which see.
        REST is passed as the rest of the command line arguments to Prolog.""")
    _sweep_defalias(env, "sweeprolog-initialized-p", 0, 0,
        @cfunction(_sweep_is_initialized_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        "Return t if Prolog is initialized, else return nil.")
    _sweep_defalias(env, "sweeprolog-open-query", 4, 5,
        @cfunction(_sweep_open_query_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        """
        Query Prolog.
        ARG1 is a string denoting the context module for the query.
        ARG2 and ARG3 are strings designating the module and predicate name of the Prolog predicate to invoke, which must be of arity 2.
        ARG4 is any object that can be converted to a Prolog term, and will be passed as the first argument of the invoked predicate.
        The second argument of the predicate is left unbound and is assumed to treated by the invoked predicate as an output variable.
        If ARG5 is non-nil, reverse the order of the predicate arguments such that the first argument is the output variable and the second argument is the input term derived from ARG4.
        Further instantiations of the output variable can be examined via `sweeprolog-next-solution'."""
    )
    _sweep_defalias(env, "sweeprolog-next-solution", 0, 0,
        @cfunction(_sweep_next_solution_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        """
        Return the next solution from Prolog, or nil if there are none.
        See also `sweeprolog-open-query'.""")
    _sweep_defalias(env, "sweeprolog-cut-query", 0, 0,
        @cfunction(_sweep_cut_query_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        """
        Finalize the current Prolog query.
        This function retains the current instantiation of the query variables.""")
    _sweep_defalias(env, "sweeprolog-close-query", 0, 0,
        @cfunction(_sweep_close_query_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        """
        Finalize the current Prolog query.
        This function drops the current instantiation of the query variables.""")
    _sweep_defalias(env, "sweeprolog-cleanup", 0, 0,
        @cfunction(_sweep_cleanup_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        "Cleanup Prolog.")
    _sweep_defalias(env, "sweeprolog-open-channel", 1, 1,
        @cfunction(_sweep_open_channel_entry, emacs_value,
            (emacs_env_t, Int, Ptr{emacs_value}, Ptr{Cvoid})),
        "Open channel.")

    provide(env, "sweep-module")

    return 0
end
