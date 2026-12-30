# UPSTREAM: swipl-devel packages/cpp/test_ffi.c @ 264f8d3b74d5
# CLASS: code
# COPYRIGHT: Copyright (c)  2022-2023, SWI-Prolog Solutions b.v.
# The foreign predicates of packages-cpp's test_ffi.c in Julia, so that packages/cpp/test_ffi.pl runs.
# Upstream builds test_ffi as a test-only plugin; here it is a static extension (src/pl-load.jl) like the others.
# Not ported: `uninstall_test_ffi` (it checks and frees the text `install_test_ffi` allocated; none is allocated here). The C `PL_STRINGS_MARK/RELEASE` pairs have no counterpart: a text here is a Julia vector.

# PORT: test_ffi.c range_ctxt as test_ffi_range_ctxt
"`struct range_ctxt`: the state of `range_ffialloc/3`, in memory of the C allocator as upstream's."
struct test_ffi_range_ctxt
    i::Clong
    high::Clong
end

# ORIGINAL (S13CPPX): a C `int`/`bool` result as `foreign_t`.
_ffi_rc(ok::Bool)::foreign_t = ok ? FTRUE : FFALSE

# PORT: test_ffi.c range_ffi as pl_range_ffi3_va
"`range_ffi(+Low, +High, -Result)`."
function pl_range_ffi3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    result = 0
    c = PL_foreign_control(ctx)
    if c == FRG_FIRST_CALL
        r = PL_get_long_ex(ld, t0)
        r === nothing && return FFALSE
        result = r
    elseif c == FRG_REDO
        result = PL_foreign_context(ctx)
    else                                                    # PL_PRUNED
        return FTRUE
    end
    high = PL_get_long_ex(ld, t0 + 1)
    (high === nothing || result >= high || !PL_unify_integer(ld, t0 + 2, result)) &&
        return FFALSE
    result + 1 == high && return FTRUE                      # last result: no choice point
    return PL_retry(result + 1)
end

# PORT: test_ffi.c range_ffialloc as pl_range_ffialloc3_va
"`range_ffialloc(+Low, +High, -Result)`: `range_ffi/3` with its state in an allocated context."
function pl_range_ffialloc3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    ctxt = Ptr{test_ffi_range_ctxt}(C_NULL)
    c = PL_foreign_control(ctx)
    if c == FRG_FIRST_CALL
        low = PL_get_long_ex(ld, t0)
        low === nothing && return FFALSE
        high = PL_get_long_ex(ld, t0 + 1)
        high === nothing && return FFALSE
        ctxt = Ptr{test_ffi_range_ctxt}(Libc.malloc(sizeof(test_ffi_range_ctxt)))
        ctxt == C_NULL && return _ffi_rc(PL_resource_error(ld, "memory"))
        unsafe_store!(ctxt, test_ffi_range_ctxt(low, high))
    else
        ctxt = Ptr{test_ffi_range_ctxt}(PL_foreign_context_address(ctx) % UInt)
        if c != FRG_REDO                                    # PL_PRUNED
            Libc.free(ctxt)
            return FTRUE
        end
    end
    v = unsafe_load(ctxt)
    if v.i >= v.high || !PL_unify_integer(ld, t0 + 2, Int(v.i))
        Libc.free(ctxt)
        return FFALSE
    end
    v = test_ffi_range_ctxt(v.i + 1, v.high)
    if v.i == v.high
        Libc.free(ctxt)
        return FTRUE                                        # last result: no choice point
    end
    unsafe_store!(ctxt, v)
    return PL_retry_address(Int(UInt(ctxt)))
end

# ORIGINAL (S13CPPX): the C `%s` of `Sfprintf`: each byte goes out as one code point.
function _ffi_put_bytes(s::IOSTREAM, b)::Nothing
    for c in b
        Sputcode(Int(c), s)
    end
    return nothing
end

# PORT: test_ffi.c w_atom_ffi_ as pl_w_atom_ffi2_va
"`w_atom_ffi_(+Stream, +Atom)`: write `/Atom/Length` from the atom's wide characters."
function pl_w_atom_ffi2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_stream(ld, t0, SIO_OUTPUT)
    s === nothing && return FFALSE
    a = PL_get_atom_ex(ld, t0 + 1)
    a === nothing && return FFALSE
    w = PL_atom_wchars(ld, a)
    if w !== nothing
        len, chars = w
        _ffi_put_bytes(s, codeunits("/"))
        _ffi_put_bytes(s, view(chars, 1:len))              # %Ws: one code point each
        _ffi_put_bytes(s, codeunits("/$len"))
    end
    return FTRUE
end

# PORT: test_ffi.c atom_ffi_ as pl_atom_ffi2_va
"`atom_ffi_(+Stream, +Atom)`: write `/Atom/Length` from the atom's ISO Latin-1 characters."
function pl_atom_ffi2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = PL_get_stream(ld, t0, SIO_OUTPUT)
    s === nothing && return FFALSE
    a = PL_get_atom_ex(ld, t0 + 1)
    a === nothing && return FFALSE
    n = PL_atom_nchars(ld, a)
    if n !== nothing
        len, chars = n
        _ffi_put_bytes(s, codeunits("/"))
        _ffi_put_bytes(s, view(chars, 1:len))
        _ffi_put_bytes(s, codeunits("/$len"))
    end
    return FTRUE
end

# PORT: test_ffi.c ffi_options as test_ffi_options
const test_ffi_options = (
    PL_option_t(:quoted, OPT_BOOL),
    PL_option_t(:length, OPT_SIZE),
    PL_option_t(:callback, OPT_TERM),
    PL_option_t(:token, OPT_ATOM),
    PL_option_t(:descr, OPT_STRING)
)

# PORT: test_ffi.c ffi_options_ as pl_ffi_options2_va
"`ffi_options(-Term, +Options)`: scan `Options` and give `options(Quoted, Length, Callback, Token, Descr)`."
function pl_ffi_options2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    callback = PL_new_term_ref(ld)                          # default is a variable
    v = PL_scan_options(ld, t0 + 1, 0, "ffi_options", test_ffi_options)
    v === nothing && return FFALSE
    quoted = something(v[1], false)
    len = something(v[2], 10)
    cb = something(v[3], callback)
    token = something(v[4], mk_nil(T))
    descr = something(v[5], UInt8[])
    return _ffi_rc(
        PL_unify_term(
            _query_gd(ld), ld, t0,
            PL_FUNCTOR_CHARS, codeunits("options"), 5,
            PL_BOOL, quoted,
            PL_INT64, len,
            PL_TERM, cb,
            PL_ATOM, token,
            PL_UTF8_STRING, descr
        )
    )
end

# PORT: test_ffi.c ffi_term_chars
# DIVERGES: `(term_t)-1` (no exception) is not handled: no caller here passes it.
"The text of the term `t` as `writeq/1` writes it."
function ffi_term_chars(ld::PL_local_data{T}, t::term_t)::String where {T}
    t == 0 && return "<null-term>"
    r = PL_get_nchars(ld, t, CVT_ALL | CVT_WRITEQ | CVT_EXCEPTION, false)
    r === nothing && return "<invalid term>"
    return String(Char.(view(r[2], 1:r[1])))
end

# PORT: test_ffi.c unify_term_as_term_or_string
# The C buffer is `char buf[1000]`: the text is cut at 999 bytes.
"Unify `a2` with `a1` when `use_unify`, else with the text of `a1` as a string."
function unify_term_as_term_or_string(
    ld::PL_local_data{T}, a1::term_t, a2::term_t, use_unify::Bool
)::Bool where {T}
    a1 != 0 && use_unify && return PL_unify(ld, a1, a2)
    buf = codeunits("<null-term>")
    if a1 != 0
        r = PL_get_nchars(
            ld, a1, CVT_ALL | CVT_WRITEQ | REP_UTF8 | CVT_EXCEPTION, false
        )
        buf = if r === nothing
            codeunits("<unknown-term:$a1>")
        else
            vcat(codeunits("<$a1>:"), view(r[2], 1:r[1]))
        end
    end
    out = Vector{UInt8}(view(buf, 1:min(length(buf), 999)))
    return PL_unify_chars(ld, a2, PL_STRING | Int(REP_UTF8), length(out), out)
end

# PORT: test_ffi.c XX_Q_CLEAR_RETURN_TRUE
const XX_Q_CLEAR_RETURN_TRUE = 0x01000
# PORT: test_ffi.c XX_Q_CLOSE_QUERY
const XX_Q_CLOSE_QUERY = 0x02000
# PORT: test_ffi.c XX_Q_EXC_TERM
const XX_Q_EXC_TERM = 0x04000

# PORT: test_ffi.c query_flags_str_ as pl_query_flags_str2_va
# The C tests `PL_Q_DETERMINITIC` (sic) with `#ifdef`, which is never defined: ",deterministic" is never written.
"`query_flags_str(+Flags, -String)`: the names of the query flags."
function pl_query_flags_str2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    flags = PL_get_integer_ex(ld, t0)
    flags === nothing && return FFALSE
    str = ""
    for (bit, name) in (
        (Int(PL_Q_DEBUG), ",debug"),
        (Int(PL_Q_NORMAL), ",normal"),
        (Int(PL_Q_NODEBUG), ",nodebug"),
        (Int(PL_Q_CATCH_EXCEPTION), ",catch_exception"),
        (Int(PL_Q_PASS_EXCEPTION), ",pass_exception"),
        (Int(PL_Q_ALLOW_YIELD), ",allow_yield"),
        (Int(PL_Q_EXT_STATUS), ",ext_status"),
        (XX_Q_CLEAR_RETURN_TRUE, ",clear_return_true"),
        (XX_Q_CLOSE_QUERY, ",close_query"),
        (XX_Q_EXC_TERM, ",exc_term")
    )
        (flags & bit) != 0 && (str *= name)
    end
    return _ffi_rc(PL_unify_string_chars(ld, t0 + 1, codeunits(str[2:end])))
end

# PORT: test_ffi.c query_rc_status_str_ as pl_query_rc_status_str4_va
"`query_rc_status_str(+Rc, +Flags, -Bool, -String)`: what the return code `Rc` of `PL_next_solution()` says under `Flags`."
function pl_query_rc_status_str4_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    rc = PL_get_integer_ex(ld, t0)
    rc === nothing && return FFALSE
    flags = PL_get_integer_ex(ld, t0 + 1)
    flags === nothing && return FFALSE
    rc_bool, status_str = if (flags & Int(PL_Q_EXT_STATUS)) != 0
        if rc == PL_S_EXCEPTION
            (false, "exception")
        elseif rc == PL_S_FALSE
            (false, "false")
        elseif rc == PL_S_TRUE
            (true, "true")
        elseif rc == PL_S_LAST
            (true, "last")
        elseif rc == PL_S_YIELD
            (true, "yield")
        else
            (false, "???")
        end
    elseif rc != 0
        (true, "TRUE")
    else
        (false, "FALSE")
    end
    return _ffi_rc(
        PL_unify_bool(ld, t0 + 2, rc_bool) &&
            PL_unify_string_chars(ld, t0 + 3, codeunits(status_str))
    )
end

# PORT: test_ffi.c sdprintf_ as pl_sdprintf1_va
"`sdprintf(+Term)`: print the text of `Term` with `Sdprintf()`."
function pl_sdprintf1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    Sdprintf(Serror(ld)::IOSTREAM, "%s", ffi_term_chars(ld, t0))
    return FTRUE
end

# PORT: test_ffi.c sdprintfnl_ as pl_sdprintfnl1_va
"`sdprintfnl(+Term)`: `sdprintf/1` and a newline."
function pl_sdprintfnl1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    Sdprintf(Serror(ld)::IOSTREAM, "%s\n", ffi_term_chars(ld, t0))
    return FTRUE
end

# PORT: test_ffi.c ffi_call_exc_ as pl_ffi_call_exc6_va
"`ffi_call_exc(+Goal, +Flags, -Exc0, -ExcQid, -Exc02, -NextRc)`."
function pl_ffi_call_exc6_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    call_pred = PL_predicate(ld, "call", 1, nothing)
    flags = PL_get_integer_ex(ld, t0 + 1)
    flags === nothing && return FFALSE
    qid = PL_open_query(gd, ld, nothing, flags % UInt32, call_pred, t0)
    qid == 0 && return FFALSE
    next_rc = PL_next_solution(gd, ld, qid)
    if !PL_unify_integer(ld, t0 + 5, next_rc)
        PL_close_query(ld, qid)
        return FFALSE
    end
    exc_term = (flags & XX_Q_EXC_TERM) != 0
    exc_0 = PL_exception(ld, 0)
    exc_qid = PL_exception(ld, qid)
    if !unify_term_as_term_or_string(ld, exc_0, t0 + 2, exc_term) ||
        !unify_term_as_term_or_string(ld, exc_qid, t0 + 3, exc_term)
        PL_close_query(ld, qid)
        return FFALSE
    end
    cut_rc = if (flags & XX_Q_CLOSE_QUERY) != 0
        PL_close_query(ld, qid)
    else
        PL_cut_query(ld, qid)
    end
    exc_0_2 = PL_exception(ld, 0)
    unify_term_as_term_or_string(ld, exc_0_2, t0 + 4, exc_term) || return FFALSE
    if (flags & XX_Q_CLEAR_RETURN_TRUE) != 0
        PL_clear_exception(ld)
        return FTRUE
    end
    return _ffi_rc(next_rc != 0 && cut_rc != 0)
end

# PORT: test_ffi.c test_environ as test_ffi_environ
const test_ffi_environ = (
    "SHELL=/bin/bash",
    "TERMCAP=",
    "PWD=/home/programmer/src/swipl-devel",
    "LANG=en_US.UTF-8"
)

# PORT: test_ffi.c ffi_get_environ1_ as pl_ffi_get_environ1_va
"`ffi_get_environ1(-Env)`: the list built head to tail."
function pl_ffi_get_environ1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    tail = PL_copy_term_ref(ld, t0)
    item = PL_new_term_ref(ld)
    for e in test_ffi_environ
        (
            PL_unify_list(ld, tail, item, tail) &&
            PL_unify_atom_chars(ld, item, codeunits(e))
        ) || return FFALSE
    end
    return _ffi_rc(PL_unify_nil(ld, tail))
end

# PORT: test_ffi.c ffi_get_environ2_ as pl_ffi_get_environ2_va
"`ffi_get_environ2(-Env)`: the list built tail to head."
function pl_ffi_get_environ2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    item = PL_new_term_ref(ld)
    l = PL_new_term_ref(ld)
    PL_put_nil(ld, l)
    for n in length(test_ffi_environ):-1:1
        (
            PL_put_atom_chars(ld, item, codeunits(test_ffi_environ[n])) &&
            PL_cons_list(ld, l, item, l)
        ) || return FFALSE
    end
    return _ffi_rc(PL_unify(ld, l, t0))
end

# PORT: test_ffi.c ffi_write_atoms_ as pl_ffi_write_atoms2_va
"`ffi_write_atoms(+Stream, +Atoms)`: one atom per line."
function pl_ffi_write_atoms2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    head = PL_new_term_ref(ld)                              # the elements
    tail = PL_copy_term_ref(ld, t0 + 1)                     # copy (we modify tail)
    stream = PL_get_stream(ld, t0, SIO_OUTPUT)
    stream === nothing && return FFALSE
    rc = true
    while rc && PL_get_list_ex(ld, tail, head, tail)
        s = PL_get_chars(ld, head, CVT_ATOM | REP_UTF8 | CVT_EXCEPTION)
        rc = s !== nothing
        if s !== nothing
            _ffi_put_bytes(stream, s)
            Sputcode(Int('\n'), stream)
        end
    end
    return _ffi_rc(PL_release_stream(ld, stream) && rc && PL_get_nil_ex(ld, tail))
end

# PORT: test_ffi.c ffi_write_int32_ as pl_ffi_write_int322_va
"`ffi_write_int32(+Stream, +Integer)`: in the .qlf file's integer format."
function pl_ffi_write_int322_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    v = PL_cvt_i_int32(ld, t0 + 1)
    v === nothing && return FFALSE
    stream = PL_get_stream(ld, t0, SIO_OUTPUT)
    stream === nothing && return FFALSE
    rc = PL_qlf_put_int32(v % Int32, stream)
    return _ffi_rc(PL_release_stream(ld, stream) && rc)
end

# PORT: test_ffi.c ffi_read_int32_ as pl_ffi_read_int322_va
"`ffi_read_int32(+Stream, -Integer)`."
function pl_ffi_read_int322_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    stream = PL_get_stream(ld, t0, SIO_INPUT)
    stream === nothing && return FFALSE
    _, v = PL_qlf_get_int32(stream)
    rc = PL_unify_integer(ld, t0 + 1, Int(v))
    return _ffi_rc(PL_release_stream(ld, stream) && rc)
end

# PORT: test_ffi.c ffi_write_int64_ as pl_ffi_write_int642_va
"`ffi_write_int64(+Stream, +Integer)`: in the .qlf file's integer format."
function pl_ffi_write_int642_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    v = PL_cvt_i_int64(ld, t0 + 1)
    v === nothing && return FFALSE
    stream = PL_get_stream(ld, t0, SIO_OUTPUT)
    stream === nothing && return FFALSE
    rc = PL_qlf_put_int64(Int64(v), stream)
    return _ffi_rc(PL_release_stream(ld, stream) && rc)
end

# PORT: test_ffi.c ffi_read_int64_ as pl_ffi_read_int642_va
"`ffi_read_int64(+Stream, -Integer)`."
function pl_ffi_read_int642_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    stream = PL_get_stream(ld, t0, SIO_INPUT)
    stream === nothing && return FFALSE
    _, v = PL_qlf_get_int64(stream)
    rc = PL_unify_int64(ld, t0 + 1, Int(v))
    return _ffi_rc(PL_release_stream(ld, stream) && rc)
end

# ORIGINAL (S13CPPX): `PL_get_atom_chars()` as a `String`.
function _ffi_atom_string(ld::PL_local_data{T}, t::term_t)::Union{Nothing, String} where {T}
    return _atom_cstring(ld, t)
end

# PORT: test_ffi.c ffi_count_solutions_ as pl_ffi_count_solutions2_va
# SYNC: 10.1.21 (packages-cpp 264f8d3)
"""
`ffi_count_solutions(+Name, -Count)`: count the solutions of `test_ffi:Name/0`, opening the query directly on the
predicate rather than through `call/1`.
"""
function pl_ffi_count_solutions2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = _ffi_atom_string(ld, t0)
    name === nothing && return _ffi_rc(PL_type_error(ld, "atom", t0))

    pred = PL_predicate(ld, name, 0, "test_ffi")
    qid = PL_open_query(gd, ld, nothing, UInt32(PL_Q_PASS_EXCEPTION), pred, 0)
    qid == 0 && return FFALSE
    count = 0
    while PL_next_solution(gd, ld, qid) != 0
        count += 1
    end
    ok = PL_exception(ld, qid) == 0
    (PL_cut_query(ld, qid) == 0 || !ok) && return FFALSE
    return _ffi_rc(PL_unify_integer(ld, t0 + 1, count))
end

# PORT: test_ffi.c ignore_signal
ignore_signal(sig::Cint)::Cvoid = nothing

# PORT: test_ffi.c ffi_exception_with_signal_ as pl_ffi_exception_with_signal2_va
# SYNC: 10.1.21 (packages-cpp 264f8d3)
# DIVERGES: upstream keeps the signal it allocated in a static variable; here it is found again by its handler in the
# table of the database, as the kernel keeps no mutable state at module level.
"""
`ffi_exception_with_signal(:Goal, -String)`: run `Goal`, which must raise an exception, using `PL_Q_PASS_EXCEPTION`. With
the exception pending, raise a signal and convert the exception to a string. A signal raised while an exception is pending
must not make the conversion fail: signal handling is deferred. The signal is a synthetic one in the Prolog range.
"""
function pl_ffi_exception_with_signal2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    call_pred = PL_predicate(ld, "call", 1, nothing)
    handler = Int(UInt(@cfunction(ignore_signal, Cvoid, (Cint,))))
    ok = false

    sig = something(findfirst(sh -> sh.handler == handler, gd.signals_handlers), 0)
    if sig != 0
        sig += MINSIGNAL - 1                         # the inverse of SIGNAL_INDEX
    else
        act = pl_sigaction_t{T}(handler, nothing, PLSIG_SYNC)
        sig = PL_sigaction(gd.signals_handlers, 0, act, nothing)
        sig <= 0 && return _ffi_rc(PL_resource_error(ld, "signals"))
    end

    qid = PL_open_query(gd, ld, nothing, UInt32(PL_Q_PASS_EXCEPTION), call_pred, t0)
    qid == 0 && return FFALSE
    if PL_next_solution(gd, ld, qid) == 0
        ex = PL_exception(ld, qid)

        if ex != 0
            PL_raise(ld, sig)
            s = PL_get_nchars(ld, ex, CVT_WRITEQ | REP_UTF8 | CVT_EXCEPTION, false)
            if s !== nothing
                ok = PL_unify_chars(
                    ld, t0 + 1, PL_STRING | Int(REP_UTF8), length(s[2]), s[2]
                )
            end
        end
    end
    PL_cut_query(ld, qid)
    PL_clear_exception(ld)

    return _ffi_rc(ok)
end

# PORT: test_ffi.c ffi_atom_arg_ as pl_ffi_atom_arg1_va
# SYNC: 10.1.21 (packages-cpp 264f8d3)
"`ffi_atom_arg(+Atom)`: a deterministic foreign predicate that validates its argument."
function pl_ffi_atom_arg1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return _ffi_rc(PL_get_atom_chars(ld, t0) !== nothing)
end

# PORT: test_ffi.c functor_ref_ffi as pl_functor_ref_ffi4_va
# SYNC: 10.1.21 (packages-cpp 264f8d3)
"""
`functor_ref_ffi(+Name, +Arity, +Refs, -Term)`: create `Name/Arity` using `PL_new_functor`, add `Refs` references using
`PL_register_functor`, unify `Term` with a compound and drop all its references using `PL_unregister_functor`. So, the
functor is only kept alive by `Term`.
"""
function pl_functor_ref_ffi4_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_atom_ex(ld, t0)
    name === nothing && return FFALSE
    arity = PL_get_size_ex(ld, t0 + 1)
    arity === nothing && return FFALSE
    refs = PL_get_integer_ex(ld, t0 + 2)
    refs === nothing && return FFALSE

    f = PL_new_functor(ld, name, arity)
    for _ in 1:refs
        PL_register_functor(ld, f)
    end
    rc = PL_unify_functor(ld, t0 + 3, name, arity)
    for _ in 1:refs
        PL_unregister_functor(ld, f)
    end
    PL_unregister_functor(ld, f)                    # reference of PL_new_functor()

    return _ffi_rc(rc)
end

# PORT: test_ffi.c throw_instantiation_error_ffi as pl_throw_instantiation_error_ffi1_va
"`throw_instantiation_error_ffi(+Culprit)`."
function pl_throw_instantiation_error_ffi1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return _ffi_rc(PL_instantiation_error(ld, t0))
end

# PORT: test_ffi.c throw_uninstantiation_error_ffi as pl_throw_uninstantiation_error_ffi1_va
"`throw_uninstantiation_error_ffi(+Culprit)`."
function pl_throw_uninstantiation_error_ffi1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    return _ffi_rc(PL_uninstantiation_error(ld, t0))
end

# PORT: test_ffi.c throw_representation_error_ffi as pl_throw_representation_error_ffi1_va
"`throw_representation_error_ffi(+Resource)`."
function pl_throw_representation_error_ffi1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = _ffi_atom_string(ld, t0)
    s === nothing && return FFALSE
    return _ffi_rc(PL_representation_error(ld, s))
end

# PORT: test_ffi.c throw_type_error_ffi as pl_throw_type_error_ffi2_va
"`throw_type_error_ffi(+Expected, +Culprit)`."
function pl_throw_type_error_ffi2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = _ffi_atom_string(ld, t0)
    s === nothing && return FFALSE
    return _ffi_rc(PL_type_error(ld, s, t0 + 1))
end

# PORT: test_ffi.c throw_domain_error_ffi as pl_throw_domain_error_ffi2_va
"`throw_domain_error_ffi(+Expected, +Culprit)`."
function pl_throw_domain_error_ffi2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = _ffi_atom_string(ld, t0)
    s === nothing && return FFALSE
    return _ffi_rc(PL_domain_error(ld, s, t0 + 1))
end

# PORT: test_ffi.c throw_existence_error_ffi as pl_throw_existence_error_ffi2_va
"`throw_existence_error_ffi(+Type, +Culprit)`."
function pl_throw_existence_error_ffi2_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = _ffi_atom_string(ld, t0)
    s === nothing && return FFALSE
    return _ffi_rc(PL_existence_error(ld, s, t0 + 1))
end

# PORT: test_ffi.c throw_permission_error_ffi as pl_throw_permission_error_ffi3_va
"`throw_permission_error_ffi(+Operation, +Type, +Culprit)`."
function pl_throw_permission_error_ffi3_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    op = _ffi_atom_string(ld, t0)
    op === nothing && return FFALSE
    type = _ffi_atom_string(ld, t0 + 1)
    type === nothing && return FFALSE
    return _ffi_rc(PL_permission_error(ld, op, type, t0 + 2))
end

# PORT: test_ffi.c throw_resource_error_ffi as pl_throw_resource_error_ffi1_va
"`throw_resource_error_ffi(+Resource)`."
function pl_throw_resource_error_ffi1_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    s = _ffi_atom_string(ld, t0)
    s === nothing && return FFALSE
    return _ffi_rc(PL_resource_error(ld, s))
end

# PORT: test_ffi.c arg_value_flags as test_ffi_arg_value_flags
# DIVERGES: `BUF_MALLOC` and `BUF_ALLOW_STACK` are 0: a text is a Julia vector, there are no buffer rings.
const test_ffi_arg_value_flags = (
    ("atom", CVT_ATOM),
    ("integer", CVT_INTEGER),
    ("xinteger", CVT_XINTEGER),
    ("rational", CVT_RATIONAL),
    ("float", CVT_FLOAT),                                   # PL_AS_FLOAT
    ("exception", CVT_EXCEPTION),
    ("utf8", REP_UTF8),
    ("malloc", 0x00000000),
    ("allow_stack", 0x00000000)
)

# PORT: test_ffi.c unify_arg_value
# (`is_text_value` only says which texts `BUF_MALLOC` must free: not needed.)
# The C's `const pl_value_t *v` is `&v[i]`: the vector and the index here. A member of the union `v->value` is a type assertion: the tag
# `type` says which one `PL_get_arg_values` set.
"Unify `t` with the `Type(Value)` term of the argument value `v[i]`."
function unify_arg_value(
    ld::PL_local_data{T}, t::term_t, v::Vector{pl_value_t{T}}, i::Int, flags::UInt32
)::Bool where {T}
    gd = _query_gd(ld)
    type, value, len = v[i]
    rep = Int(flags & REP_UTF8)
    as_float = (flags & CVT_FLOAT) != 0
    name = ""
    if type == PL_VARIABLE
        return PL_unify_atom_chars(ld, t, codeunits("var"))
    elseif type == PL_NIL
        return PL_unify_atom_chars(ld, t, codeunits("nil"))
    elseif type == PL_BLOB
        return PL_unify_atom_chars(ld, t, codeunits("blob"))
    elseif type == PL_ATOM
        (flags & CVT_ATOM) == 0 &&
            return PL_unify_term(
                gd, ld, t, PL_FUNCTOR_CHARS, codeunits("atom"), 1, PL_ATOM, value::T
            )
        name = "atom_text"
    elseif type == PL_STRING
        name = "string"
    elseif type == PL_INT64
        as_float &&
            return PL_unify_term(
                gd, ld, t, PL_FUNCTOR_CHARS, codeunits("float"), 1, PL_FLOAT, value::Float64
            )
        return PL_unify_term(
            gd, ld, t, PL_FUNCTOR_CHARS, codeunits("int"), 1, PL_INT64, value::Int
        )
    elseif type == PL_INTEGER || type == PL_RATIONAL
        as_float &&
            return PL_unify_term(
                gd, ld, t, PL_FUNCTOR_CHARS, codeunits("float"), 1, PL_FLOAT, value::Float64
            )
        name = type == PL_INTEGER ? "big_text" : "rat_text"
    elseif type == PL_FLOAT
        return PL_unify_term(
            gd, ld, t, PL_FUNCTOR_CHARS, codeunits("float"), 1, PL_FLOAT, value::Float64
        )
    elseif type == PL_TERM || type == PL_LIST_PAIR || type == PL_DICT
        kind = if type == PL_TERM
            "term"
        elseif type == PL_LIST_PAIR
            "list_pair"
        else
            "dict"
        end
        fname, arity = value::Tuple{T, Int}
        return PL_unify_term(
            gd, ld, t, PL_FUNCTOR_CHARS, codeunits(kind), 2, PL_ATOM, fname, PL_INT64, arity
        )
    else
        return PL_unify_atom_chars(ld, t, codeunits("unknown"))
    end
    a = PL_new_term_ref(ld)
    return PL_unify_chars(ld, a, PL_STRING | rep, len, value::Vector{UInt8}) &&
           PL_unify_term(gd, ld, t, PL_FUNCTOR_CHARS, codeunits(name), 1, PL_TERM, a)
end

# PORT: test_ffi.c arg_values_ffi as pl_arg_values_ffi5_va
"`arg_values_ffi(+Term, +From, +Count, +Flags, -Values)`: `PL_get_arg_values()` as a list."
function pl_arg_values_ffi5_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    flags = UInt32(0)
    tail = PL_copy_term_ref(ld, t0 + 3)
    head = PL_new_term_ref(ld)
    from = PL_get_size_ex(ld, t0 + 1)
    from === nothing && return FFALSE
    count = PL_get_size_ex(ld, t0 + 2)
    count === nothing && return FFALSE
    count > 10 && return _ffi_rc(PL_domain_error(ld, "count", t0 + 2))
    while PL_get_list(ld, tail, head, tail)
        s = _ffi_atom_string(ld, head)
        s === nothing && return _ffi_rc(PL_type_error(ld, "atom", head))
        found = false
        for (name, flag) in test_ffi_arg_value_flags
            if name == s
                flags |= UInt32(flag)
                found = true
                break
            end
        end
        found || return _ffi_rc(PL_domain_error(ld, "arg_value_flag", head))
    end
    v = PL_get_arg_values(ld, t0, from, count, flags)
    v === nothing && return FFALSE
    vt = PL_copy_term_ref(ld, t0 + 4)
    rc = true
    for i in 1:count
        rc || break
        rc = PL_unify_list(ld, vt, head, vt) && unify_arg_value(ld, head, v, i, flags)
    end
    return _ffi_rc(rc && PL_unify_nil(ld, vt))
end

# PORT: test_ffi.c slice_elem
"Append `Index-Elem` to the list `tail`; stops at the atom `stop` (test_ffi.c)."
function slice_elem(
    ld::PL_local_data{T}, elem::term_t, index::Int, tail::term_t, head::term_t
)::Bool where {T}
    a = PL_get_atom(ld, elem)
    if a !== nothing
        _dl_atom_is(T, a, :stop) && return false
        _dl_atom_is(T, a, :throw) && return PL_domain_error(ld, "no_throw", elem)
        if _dl_atom_is(T, a, :gc) &&
            !PL_call_predicate(
            _query_gd(ld), ld, nothing, PL_Q_PASS_EXCEPTION,
            PL_predicate(ld, "garbage_collect", 0, "system"), 0
        )
            return false
        end
    end
    return PL_unify_list(ld, tail, head, tail) &&
           PL_unify_term(
        _query_gd(ld), ld, head, PL_FUNCTOR_CHARS, codeunits("-"), 2,
        PL_INT64, index, PL_TERM, elem
    )
end

# PORT: test_ffi.c list_slice_ffi as pl_list_slice_ffi6_va
# (test_ffi.c's `slice_closure` is what the closure below captures)
# The C's closure struct is what the Julia closure below captures.
"`list_slice_ffi(+List, +Start, +Length, +Flags, -Elems, -Count)`: `PL_get_list_slice()`."
function pl_list_slice_ffi6_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    start = PL_get_size_ex(ld, t0 + 1)
    start === nothing && return FFALSE
    l = PL_get_int64_ex(ld, t0 + 2)
    l === nothing && return FFALSE
    len = l < 0 ? -1 : l
    flags = UInt32(0)
    !PL_is_variable(ld, t0 + 3) && !PL_get_nil(ld, t0 + 3) && (flags = CVT_EXCEPTION)
    tail = PL_copy_term_ref(ld, t0 + 4)
    head = PL_new_term_ref(ld)
    func = (elem::term_t, index::Int) -> slice_elem(ld, elem, index, tail, head)
    rc, count = PL_get_list_slice(ld, t0, start, len, func, flags)
    return _ffi_rc(
        rc && PL_unify_nil(ld, tail) && PL_unify_uint64(ld, t0 + 5, UInt64(count))
    )
end

# PORT: test_ffi.c int_info_ffi as pl_int_info_ffi5_va
"`int_info_ffi(+Name, +I1, +I2, +I3, ?Term)`: unify `Term` with `int_info(Name, I1, I2, I3)`."
function pl_int_info_ffi5_va(
    ld::PL_local_data{T}, t0::term_t, ac::Int, ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_atom_chars(ld, t0)
    name === nothing && return FFALSE
    i1 = PL_get_integer_ex(ld, t0 + 1)
    i1 === nothing && return FFALSE
    i2 = PL_get_integer_ex(ld, t0 + 2)
    i2 === nothing && return FFALSE
    i3 = PL_get_integer_ex(ld, t0 + 3)
    i3 === nothing && return FFALSE
    name_t = PL_new_term_ref(ld)
    i1_t = PL_new_term_ref(ld)
    i2_t = PL_new_term_ref(ld)
    i3_t = PL_new_term_ref(ld)
    if !PL_put_atom_chars(ld, name_t, name) ||
        !PL_put_int64(ld, i1_t, i1) ||
        !PL_put_int64(ld, i2_t, i2) ||
        !PL_put_int64(ld, i3_t, i3)
        return FFALSE
    end
    a0 = PL_new_term_refs(ld, 4)
    if !PL_put_term(ld, a0 + 0, name_t) ||
        !PL_put_term(ld, a0 + 1, i1_t) ||
        !PL_put_term(ld, a0 + 2, i2_t) ||
        !PL_put_term(ld, a0 + 3, i3_t)
        return FFALSE
    end
    f = PL_new_functor(ld, mk_sym(T, :int_info), 4)
    c = PL_new_term_ref(ld)
    PL_cons_functor_v(ld, c, f, a0) || return FFALSE
    return _ffi_rc(PL_unify(ld, c, t0 + 4))
end

# PORT: test_ffi.c install_test_ffi as test_ffi_extension
# (the `PL_register_foreign` calls, as the table src/pl-ext.jl binds)
"The predicates `install_test_ffi` registers."
const test_ffi_extension = (
    PL_extension(
        "range_ffi", 3, pl_range_ffi3_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "range_ffialloc", 3, pl_range_ffialloc3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("w_atom_ffi_", 2, pl_w_atom_ffi2_va, PL_FA_VARARGS),
    PL_extension("atom_ffi_", 2, pl_atom_ffi2_va, PL_FA_VARARGS),
    PL_extension("ffi_options", 2, pl_ffi_options2_va, PL_FA_VARARGS),
    PL_extension("ffi_call_exc", 6, pl_ffi_call_exc6_va, PL_FA_VARARGS),
    PL_extension("ffi_count_solutions", 2, pl_ffi_count_solutions2_va, PL_FA_VARARGS),
    PL_extension("ffi_atom_arg", 1, pl_ffi_atom_arg1_va, PL_FA_VARARGS),
    PL_extension(
        "ffi_exception_with_signal", 2, pl_ffi_exception_with_signal2_va, PL_FA_VARARGS
    ),
    PL_extension("sdprintf", 1, pl_sdprintf1_va, PL_FA_VARARGS),
    PL_extension("sdprintfnl", 1, pl_sdprintfnl1_va, PL_FA_VARARGS),
    PL_extension("query_flags_str", 2, pl_query_flags_str2_va, PL_FA_VARARGS),
    PL_extension("query_rc_status_str", 4, pl_query_rc_status_str4_va, PL_FA_VARARGS),
    PL_extension("ffi_get_environ1", 1, pl_ffi_get_environ1_va, PL_FA_VARARGS),
    PL_extension("ffi_get_environ2", 1, pl_ffi_get_environ2_va, PL_FA_VARARGS),
    PL_extension("ffi_write_atoms", 2, pl_ffi_write_atoms2_va, PL_FA_VARARGS),
    PL_extension("ffi_write_int32", 2, pl_ffi_write_int322_va, PL_FA_VARARGS),
    PL_extension("ffi_read_int32", 2, pl_ffi_read_int322_va, PL_FA_VARARGS),
    PL_extension("ffi_write_int64", 2, pl_ffi_write_int642_va, PL_FA_VARARGS),
    PL_extension("ffi_read_int64", 2, pl_ffi_read_int642_va, PL_FA_VARARGS),
    PL_extension(
        "throw_instantiation_error_ffi", 1, pl_throw_instantiation_error_ffi1_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_uninstantiation_error_ffi", 1, pl_throw_uninstantiation_error_ffi1_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_representation_error_ffi", 1, pl_throw_representation_error_ffi1_va,
        PL_FA_VARARGS
    ),
    PL_extension("throw_type_error_ffi", 2, pl_throw_type_error_ffi2_va, PL_FA_VARARGS),
    PL_extension(
        "throw_domain_error_ffi", 2, pl_throw_domain_error_ffi2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "throw_existence_error_ffi", 2, pl_throw_existence_error_ffi2_va, PL_FA_VARARGS
    ),
    PL_extension(
        "throw_permission_error_ffi", 3, pl_throw_permission_error_ffi3_va,
        PL_FA_VARARGS
    ),
    PL_extension(
        "throw_resource_error_ffi", 1, pl_throw_resource_error_ffi1_va, PL_FA_VARARGS
    ),
    PL_extension("int_info_ffi", 5, pl_int_info_ffi5_va, PL_FA_VARARGS),
    PL_extension("functor_ref_ffi", 4, pl_functor_ref_ffi4_va, PL_FA_VARARGS),
    PL_extension("arg_values_ffi", 5, pl_arg_values_ffi5_va, PL_FA_VARARGS),
    PL_extension("list_slice_ffi", 6, pl_list_slice_ffi6_va, PL_FA_VARARGS)
)

# PORT: test_ffi.c install_test_ffi
# DIVERGES: binds into `m` at `_EXT_TEST_FFI_FIRST + k` (src/pl-ext.jl).
"Register the predicates of test_ffi in the module `m`."
function install_test_ffi(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(test_ffi_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_TEST_FFI_FIRST + k, e.flags)
    end
    return nothing
end
