# UPSTREAM: swipl-devel src/pl-dde.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-error.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/pl-dde.c (`#ifdef __WINDOWS__`, `#if O_DDE`), read from the pin (git show 18168e62) for this file
#
# DDE (pl-dde.c), step PLAT1: the Windows DDE client and server of `library(dde)`. The file is compiled upstream
# only for `__WINDOWS__ && O_DDE`; the kernel runs elsewhere, so the logic is written here over a SEAM and tested on Linux:
#   - the DDEML calls (DdeInitializeW, DdeConnect, DdeClientTransaction, DdeQueryStringW, ...: 16 of them) are generic functions
#     over an `api::dde_api`; `dde_refusal_api{T}` raises a `NotPortedError` naming the Windows call, a test (or a Windows build)
#     supplies a `dde_api` of its own whose methods answer as DDEML does (`DdeInitializeW` and the callback: a seam of its own
#     binds `DdeCallback`);
#   - the C statics (`conv_handle`, `server_handle`, `MODULE_dde`, the five `FUNCTOR_dde_*`, `LD->os.dde_instance`, the lock `L_DDE`,
#     the `static int done` of `dde_init_constants`) are the fields of the caller-owned `dde_state{T, A}`
#     (tools/lint_globals.jl refuses module-level mutable state);
#   - every function that reads the term interface takes the local data `ld` and the state `st`.
# What is NOT here is the DDEML itself (the Win32 DLL): its names stay the seam. The constants of <ddeml.h> (the Windows SDK, not in the
# pin) are written from that header and are used only to name the cases of `dde_error_message` and `DdeCallback`, so their numeric
# values matter to a Windows seam and not to the logic.
# DIVERGES (file-wide):
#   - `wchar_t` is 16 bits on Windows and 32 bits in the kernel's `PL_unify_wchars`/`PL_get_wchars`: text crosses the seam as UTF-16
#     units (`Vector{UInt16}`), converted by `_dde_utf16` and `_dde_wchars` (the surrogate pairs `PL_unify_text` combines for a 16-bit
#     `wchar_t`), and a byte count is `(len+1)*sizeof(wchar_t)` with `sizeof(wchar_t) == 2` (`_DDE_WCHAR_SIZE`);
#   - `PL_LOCK(L_DDE)` locks `st.lock` (the kernel's lock table omits the Windows-only L_DDE, src/pl-thread.jl), `GET_LD`/`LD->os.dde_instance`
#     are `ld` and `st.dde_instance`; `PL_thread_at_exit(dde_uninitialise, ...)` has no Julia equivalent and is counted in
#     `st.thread_exit_registered` (the caller runs `dde_uninitialise` when a thread ends);
#   - `PL_pred(FUNCTOR_x, MODULE_dde)` is `lookupProcedure(name, arity, module)` over the (name, arity) pairs of `dde_init_constants`
#     (`lookupFunctorDef` of upstream only enters the functor in the table); `PL_no_memory()` after a failed `malloc` has no Julia
#     equivalent (an allocation does not answer NULL), so those two branches are not written;
#   - `ERR_DDE_OP` is not in the kernel's `PL_error_code` enum: the error is built by `PL_dde_op_error` below.
#   - `DEBUG(...)` messages are dropped.

"The most DDE conversations of a process (pl-dde.c:51 `MAX_CONVERSATIONS`)."
const MAX_CONVERSATIONS = 32
"The string and data buffers that fit on the stack (pl-dde.c:50 `FASTBUFSIZE`): a result this long is queried again."
const FASTBUFSIZE = 512
"A timeout of 0 or less waits for the largest positive int (pl-dde.c:52 `TIMEOUT_VERY_LONG`)."
const TIMEOUT_VERY_LONG = Int(0x7fffffff)
"`sizeof(wchar_t)` on Windows."
const _DDE_WCHAR_SIZE = 2

# <ddeml.h> (the Windows SDK; written from the header)
const DMLERR_NO_ERROR = 0
const DMLERR_FIRST = Int(0x4000)
const DMLERR_ADVACKTIMEOUT = Int(0x4000)
const DMLERR_BUSY = Int(0x4001)
const DMLERR_DATAACKTIMEOUT = Int(0x4002)
const DMLERR_DLL_NOT_INITIALIZED = Int(0x4003)
const DMLERR_EXECACKTIMEOUT = Int(0x4005)
const DMLERR_INVALIDPARAMETER = Int(0x4006)
const DMLERR_MEMORY_ERROR = Int(0x4008)
const DMLERR_NOTPROCESSED = Int(0x4009)
const DMLERR_NO_CONV_ESTABLISHED = Int(0x400a)
const DMLERR_POKEACKTIMEOUT = Int(0x400b)
const DMLERR_POSTMSG_FAILED = Int(0x400c)
const DMLERR_REENTRANCY = Int(0x400d)
const DMLERR_SERVER_DIED = Int(0x400e)
const DMLERR_UNADVACKTIMEOUT = Int(0x4010)
const XTYP_REQUEST = Int(0x20b0)
const XTYP_EXECUTE = Int(0x4050)
const XTYP_CONNECT = Int(0x1062)
const XTYP_CONNECT_CONFIRM = Int(0x8072)
const XTYP_POKE = Int(0x4090)
const XTYP_DISCONNECT = Int(0x80c2)
const DDE_FACK = Int(0x8000)
const DDE_FNOTPROCESSED = Int(0x0000)
const CF_TEXT = 1
const CF_UNICODETEXT = 13
const DNS_REGISTER = Int(0x0001)
const DNS_UNREGISTER = Int(0x0002)
const DNS_FILTERON = Int(0x0004)
"`APPCLASS_STANDARD|CBF_FAIL_ADVISES|CBF_FAIL_POKES|CBF_SKIP_REGISTRATIONS|CBF_SKIP_UNREGISTRATIONS` (pl-dde.c:381-383)."
const DDE_INITIALIZE_FLAGS = UInt32(0x0000 | 0x4000 | 0x10000 | 0x80000 | 0x100000)

"""
The DDEML calls pl-dde.c makes, as generic functions over a subtype of `dde_api` (the seam). The handles (`HSZ`, `HCONV`,
`HDDEDATA`) are `UInt`, 0 is NULL; text is UTF-16 units. The signatures are the ones `dde_state`'s functions call:

    DdeGetLastError(api, inst) -> Int                       DdeQueryStringW(api, inst, hsz, cchmax) -> (len, units)
    DdeCreateStringHandleW(api, inst, units) -> hsz         DdeFreeStringHandle(api, inst, hsz)
    DdeGetData(api, data, cbmax) -> (len, bytes)            DdeInitializeW(api, flags) -> (rc, inst)
    DdeUninitialize(api, inst)                              DdeNameService(api, inst, hsz, flags) -> UInt
    DdeConnect(api, inst, hservice, htopic) -> hconv        DdeDisconnect(api, hconv)
    DdeClientTransaction(api, data, cb, hconv, hitem, fmt, xtype, tmo) -> hdata
    DdeAccessData(api, hdata) -> bytes or nothing           DdeUnaccessData(api, hdata)
    DdeCreateDataHandle(api, inst, units, cb, hitem, fmt) -> hdata       DdeFreeDataHandle(api, hdata)
    WinError(api) -> String                                 (pl-nt.c: the message of `GetLastError()`)

`DdeQueryStringW` with `cchmax == 0` answers the length only (the C's `NULL, 0`); `DdeGetData` with `cbmax == 0` the size.
"""
abstract type dde_api end

"The seam's default: every DDEML call is refused by name (`NotPortedError`), there is no Windows to call."
struct dde_refusal_api{T} <: dde_api end

function _dde_refuse(::dde_refusal_api{T}, name::String) where {T}
    throw(
        NotPortedError{T}(
            mk_sym(T, Symbol(name)),
            "the DDEML call `$name` (Windows only, pl-dde.c): no Julia equivalent",
            "PLAT1"
        )
    )
end

function DdeGetLastError(api::dde_refusal_api, inst::UInt32)::Int
    _dde_refuse(api, "DdeGetLastError")
end
function DdeQueryStringW(
    api::dde_refusal_api, inst::UInt32, hsz::UInt, cchmax::Int
)::Tuple{Int, Vector{UInt16}}
    _dde_refuse(api, "DdeQueryStringW")
end
function DdeCreateStringHandleW(
    api::dde_refusal_api, inst::UInt32, units::Vector{UInt16}
)::UInt
    _dde_refuse(api, "DdeCreateStringHandleW")
end
function DdeFreeStringHandle(api::dde_refusal_api, inst::UInt32, hsz::UInt)::Nothing
    _dde_refuse(api, "DdeFreeStringHandle")
end
function DdeGetData(api::dde_refusal_api, data::UInt, cbmax::Int)::Tuple{Int, Vector{UInt8}}
    _dde_refuse(api, "DdeGetData")
end
function DdeInitializeW(api::dde_refusal_api, flags::UInt32)::Tuple{Int, UInt32}
    _dde_refuse(api, "DdeInitializeW")
end
function DdeUninitialize(api::dde_refusal_api, inst::UInt32)::Nothing
    _dde_refuse(api, "DdeUninitialize")
end
function DdeNameService(api::dde_refusal_api, inst::UInt32, hsz::UInt, flags::Int)::UInt
    _dde_refuse(api, "DdeNameService")
end
function DdeConnect(api::dde_refusal_api, inst::UInt32, hservice::UInt, htopic::UInt)::UInt
    _dde_refuse(api, "DdeConnect")
end
function DdeDisconnect(api::dde_refusal_api, hconv::UInt)::Nothing
    _dde_refuse(api, "DdeDisconnect")
end
function DdeClientTransaction(
    api::dde_refusal_api, data::Union{Nothing, UInt, Vector{UInt16}}, cb::Int, hconv::UInt,
    hitem::UInt, fmt::Int, xtype::Int, tmo::Int
)::UInt
    _dde_refuse(api, "DdeClientTransaction")
end
function DdeAccessData(api::dde_refusal_api, hdata::UInt)::Union{Nothing, Vector{UInt8}}
    _dde_refuse(api, "DdeAccessData")
end
function DdeUnaccessData(api::dde_refusal_api, hdata::UInt)::Nothing
    _dde_refuse(api, "DdeUnaccessData")
end
function DdeCreateDataHandle(
    api::dde_refusal_api, inst::UInt32, units::Vector{UInt16}, cb::Int, hitem::UInt,
    fmt::Int
)::UInt
    _dde_refuse(api, "DdeCreateDataHandle")
end
function DdeFreeDataHandle(api::dde_refusal_api, hdata::UInt)::Nothing
    _dde_refuse(api, "DdeFreeDataHandle")
end
function WinError(api::dde_refusal_api)::String
    _dde_refuse(api, "WinError")
end

# PORT: pl-dde.c conv_handle as dde_state
# (the statics `conv_handle`, `server_handle`, `MODULE_dde`, `FUNCTOR_dde_connect3`, `FUNCTOR_dde_connect_confirm3`,
# `FUNCTOR_dde_disconnect1`, `FUNCTOR_dde_request4`, `FUNCTOR_dde_execute3` of pl-dde.c:57-65, the lock `L_DDE`, `LD->os.dde_instance`
# and the `static int done` of `dde_init_constants`)
# DIVERGES: caller-owned state, not module-level state (tools/lint_globals.jl); 0 is the NULL handle, `nothing` the cleared functor.
"The state of pl-dde.c: the conversation tables, the module and functors, the DDEML instance, the lock `L_DDE` and the seam `api`."
mutable struct dde_state{T, A}
    api::A
    conv_handle::Vector{UInt}                       # HCONV conv_handle[MAX_CONVERSATIONS]
    server_handle::Vector{UInt}                     # HCONV server_handle[MAX_CONVERSATIONS]
    lock::ReentrantLock                             # PL_LOCK(L_DDE)
    dde_instance::UInt32                            # LD->os.dde_instance
    constants_done::Bool                            # dde_init_constants' `static int done`
    thread_exit_registered::Int                     # PL_thread_at_exit(dde_uninitialise, NULL, false), counted
    MODULE_dde::Union{Nothing, module_t{T}}
    FUNCTOR_dde_connect3::Union{Nothing, Tuple{T, Int}}
    FUNCTOR_dde_connect_confirm3::Union{Nothing, Tuple{T, Int}}
    FUNCTOR_dde_disconnect1::Union{Nothing, Tuple{T, Int}}
    FUNCTOR_dde_request4::Union{Nothing, Tuple{T, Int}}
    FUNCTOR_dde_execute3::Union{Nothing, Tuple{T, Int}}
end

"A fresh `dde_state` over the seam `api` (all tables empty, no instance, no constants)."
function dde_state(::Type{T}, api::A) where {T, A <: dde_api}
    return dde_state{T, A}(
        api, zeros(UInt, MAX_CONVERSATIONS), zeros(UInt, MAX_CONVERSATIONS),
        ReentrantLock(),
        UInt32(0), false, 0, nothing, nothing, nothing, nothing, nothing, nothing
    )
end

# ORIGINAL (PLAT1): UTF-16 text across the seam (`wchar_t` is 16 bits on Windows; see the file's DIVERGES).
"The UTF-16 units of the code points `w`."
function _dde_utf16(w::AbstractVector{UInt32})::Vector{UInt16}
    out = UInt16[]
    for c in w
        if c >= 0x10000
            c -= 0x10000
            push!(out, UInt16(0xd800 + (c >> 10)), UInt16(0xdc00 + (c & 0x3ff)))
        else
            push!(out, UInt16(c))
        end
    end
    return out
end

# ORIGINAL (PLAT1): the other direction; a surrogate pair is one code point, a lone surrogate stays as it is.
"The code points of the first `n` UTF-16 units of `u`."
function _dde_wchars(u::AbstractVector{UInt16}, n::Int)::Vector{UInt32}
    out = UInt32[]
    i = 1
    while i <= n
        c = UInt32(u[i])
        if 0xd800 <= c < 0xdc00 && i < n && 0xdc00 <= u[i + 1] < 0xe000
            push!(out, 0x10000 + ((c - 0xd800) << 10) + (UInt32(u[i + 1]) - 0xdc00))
            i += 2
        else
            push!(out, c)
            i += 1
        end
    end
    return out
end

# ORIGINAL (PLAT1): the little-endian 16-bit units of the first `n` of a byte buffer (`(wchar_t*)buf`).
"The first `n` little-endian UTF-16 units of the bytes `b`."
function _dde_units(b::AbstractVector{UInt8}, n::Int)::Vector{UInt16}
    return UInt16[UInt16(b[2i - 1]) | (UInt16(b[2i]) << 8) for i in 1:n]
end

# ORIGINAL (PLAT1): the length of a NUL-terminated string of units (`(size_t)-1` as the length of `PL_unify_wchars`).
"The number of units of `u` before its first 0 (all of them without one)."
function _dde_unitslen(u::AbstractVector{UInt16})::Int
    i = findfirst(==(UInt16(0)), u)
    return i === nothing ? length(u) : i - 1
end

# PORT: pl-error.c PL_error as PL_dde_op_error
# (the `ERR_DDE_OP` branch, pl-error.c:643-652)
# DIVERGES: a function of its own, not a `PL_error` code (no `ERR_DDE_OP` in the enum): `error(dde_error(Op, Err), context(…, _))`.
"Raise `error(dde_error(Op, Err), …)` (pl-error.c `ERR_DDE_OP`); `false`."
function PL_dde_op_error(ld::PL_local_data{T}, op::String, err::String)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    PL_cons_functor(
        ld, formal, _err_functor(ld, :dde_error, 2),
        _err_atom(ld, mk_sym(T, Symbol(op))), _err_atom(ld, mk_sym(T, Symbol(err)))
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-dde.c dde_error_message
# DIVERGES: no `GET_LD`; the instance is `st.dde_instance`; the message is a `String`.
"The text of the DDE error `errn`; for `errn <= 0` the last error of the instance (pl-dde.c)."
function dde_error_message(st::dde_state, errn::Int)::String
    if errn <= 0
        errn = DdeGetLastError(st.api, st.dde_instance)
    end
    if errn == DMLERR_ADVACKTIMEOUT || errn == DMLERR_DATAACKTIMEOUT ||
        errn == DMLERR_EXECACKTIMEOUT ||
        errn == DMLERR_POKEACKTIMEOUT || errn == DMLERR_UNADVACKTIMEOUT
        return "Timeout"
    elseif errn == DMLERR_BUSY
        return "Service busy"
    elseif errn == DMLERR_DLL_NOT_INITIALIZED
        return "DDL not initialised"
    elseif errn == DMLERR_INVALIDPARAMETER
        return "Invalid parameter"
    elseif errn == DMLERR_MEMORY_ERROR
        return "Memory error"
    elseif errn == DMLERR_NO_CONV_ESTABLISHED
        return "No conversation"
    elseif errn == DMLERR_NO_ERROR
        return "No error???"
    elseif errn == DMLERR_NOTPROCESSED
        return "Not processed"
    elseif errn == DMLERR_POSTMSG_FAILED
        return "PostMessage() failed"
    elseif errn == DMLERR_REENTRANCY
        return "Reentrance"
    elseif errn == DMLERR_SERVER_DIED
        return "Server died"
    else
        return "Unknown error"
    end
end

# PORT: pl-dde.c dde_warning
"Raise `dde_error(Cmd, Message)` for the last DDE error (pl-dde.c); `false`."
function dde_warning(ld::PL_local_data{T}, st::dde_state{T}, cmd::String)::Bool where {T}
    err = dde_error_message(st, -1)
    return PL_dde_op_error(ld, cmd, err)
end

# PORT: pl-dde.c unify_hsz
# DIVERGES: the C returns `NULL_ATOM` (0) after a failed first query: `false`; a string longer than the buffer is queried a second
# time for its length, and when that answers 0 or less the C unifies `buf` with that length: written as it is.
"Unify `term` with the atom of the string handle `hsz` (pl-dde.c)."
function unify_hsz(
    ld::PL_local_data{T}, st::dde_state{T}, ddeInst::UInt32, term::term_t, hsz::UInt
)::Bool where {T}
    len, buf = DdeQueryStringW(st.api, ddeInst, hsz, FASTBUFSIZE - 1)
    if len == 0
        dde_warning(ld, st, "string handle")
        return false
    end
    if len == FASTBUFSIZE - 1
        len, _ = DdeQueryStringW(st.api, ddeInst, hsz, 0)
        if len > 0
            _, b2 = DdeQueryStringW(st.api, ddeInst, hsz, len + 1)
            return PL_unify_wchars(ld, term, PL_ATOM, len, _dde_wchars(b2, len))
        end
        dde_warning(ld, st, "string handle")
    end
    return PL_unify_wchars(ld, term, PL_ATOM, max(len, 0), _dde_wchars(buf, max(len, 0)))
end

# PORT: pl-dde.c unify_hdata
# DIVERGES: the C returns `word` (`dde_warning`'s 0, or the unify result): a `Bool`; the size of the data is in bytes, the text in
# `len/sizeof(wchar_t)-1` units (the terminating 0 is not part of the atom).
"Unify `t` with the atom of the text the DDE data handle `data` holds (pl-dde.c)."
function unify_hdata(
    ld::PL_local_data{T}, st::dde_state{T}, t::term_t, data::UInt
)::Bool where {T}
    len, buf = DdeGetData(st.api, data, FASTBUFSIZE)
    if len == 0
        return dde_warning(ld, st, "data handle")
    end
    if len == FASTBUFSIZE
        len, _ = DdeGetData(st.api, data, 0)
        if len > 0
            _, b2 = DdeGetData(st.api, data, len)
            n = len ÷ _DDE_WCHAR_SIZE - 1
            w = _dde_wchars(_dde_units(b2, n), n)
            return PL_unify_wchars(ld, t, PL_ATOM, length(w), w)
        end
        return dde_warning(ld, st, "data handle")
    end
    n = len ÷ _DDE_WCHAR_SIZE - 1
    w = _dde_wchars(_dde_units(buf, n), n)
    return PL_unify_wchars(ld, t, PL_ATOM, length(w), w)
end

# PORT: pl-dde.c get_hsz
# DIVERGES: answers the handle, or `nothing` where the C returns false (and leaves `*rval` alone); `assert(s[len] == 0)` has no
# Julia equivalent: the units get their terminating 0 here.
"The string handle of the text `data` holds (`CVT_ALL|CVT_EXCEPTION`), or `nothing` after the error (pl-dde.c)."
function get_hsz(
    ld::PL_local_data{T}, st::dde_state{T}, ddeInst::UInt32, data::term_t
)::Union{Nothing, UInt} where {T}
    w = PL_get_wchars(ld, data, CVT_ALL | CVT_EXCEPTION)
    w === nothing && return nothing
    units = _dde_utf16(w)
    push!(units, UInt16(0))
    h = DdeCreateStringHandleW(st.api, ddeInst, units)
    h != 0 && return h
    PL_error(ld, "", 0, WinError(st.api), ERR_SYSCALL, "DdeCreateStringHandleW", 0)
    return nothing
end

# PORT: pl-dde.c allocServerHandle
# DIVERGES: answers the index, -1 after `resource_error(max_dde_handles)`.
"Store the server conversation `handle` in the first free slot; its index, or -1 (pl-dde.c)."
function allocServerHandle(
    ld::PL_local_data{T}, st::dde_state{T}, handle::UInt
)::Int where {T}
    found = 0
    lock(st.lock)
    try
        for k in 1:MAX_CONVERSATIONS
            if st.server_handle[k] == 0
                st.server_handle[k] = handle
                found = k
                break
            end
        end
    finally
        unlock(st.lock)
    end
    found > 0 && return found - 1
    PL_error(ld, "", 0, "", ERR_RESOURCE, mk_sym(T, :max_dde_handles))
    return -1
end

# PORT: pl-dde.c findServerHandle
"The index of the server conversation `handle`, or -1 (pl-dde.c; not locked)."
function findServerHandle(st::dde_state, handle::UInt)::Int
    for k in 1:MAX_CONVERSATIONS
        st.server_handle[k] == handle && return k - 1
    end
    return -1
end

# ORIGINAL (PLAT1): `PL_pred(FUNCTOR_x, MODULE_dde)` of the callback (see the file's DIVERGES).
function _dde_pred(
    st::dde_state{T}, f::Union{Nothing, Tuple{T, Int}}
)::Procedure{T} where {T}
    m = st.MODULE_dde
    (f === nothing || m === nothing) &&
        error(
            "pl-dde.c: the DDE constants are not initialised (dde_init_constants has not run, or dde_uninitialise cleared them)"
        )
    return lookupProcedure(f[1], f[2], m)
end

# PORT: pl-dde.c DdeCallback
# DIVERGES: the arguments are the ones of the C callback after the two the seam owns (`ld` and `st` are `GET_LD` and the statics),
# `dwData1`, `dwData2` and the handles `UInt`; the answer is the `HDDEDATA`/`BOOL` the callback returns as a `UInt`; `PL_call_predicate`'s
# flag is the C's `true` (1).
"The DDEML callback: a connection, its confirmation, a disconnect, an execute and a request become calls of `win_dde:\$dde_*` (pl-dde.c)."
function DdeCallback(
    ld::PL_local_data{T}, st::dde_state{T}, type::Int, fmt::Int, hconv::UInt, hsz1::UInt,
    hsz2::UInt,
    hData::UInt, dwData1::UInt, dwData2::UInt
)::UInt where {T}
    ddeInst = st.dde_instance
    gd = _query_gd(ld)
    if type == XTYP_CONNECT
        cid = PL_open_foreign_frame(ld)
        argv = PL_new_term_refs(ld, 3)
        pred = _dde_pred(st, st.FUNCTOR_dde_connect3)
        if unify_hsz(ld, st, ddeInst, argv + 0, hsz2) &&        # topic
            unify_hsz(ld, st, ddeInst, argv + 1, hsz1) &&        # service
            PL_unify_integer(ld, argv + 2, dwData2 != 0 ? 1 : 0)  # same instance
            rval = PL_call_predicate(gd, ld, st.MODULE_dde, UInt32(1), pred, argv)
        else
            rval = false
        end
        PL_discard_foreign_frame(ld, cid)
        return rval ? UInt(1) : UInt(0)
    elseif type == XTYP_CONNECT_CONFIRM
        plhandle = allocServerHandle(ld, st, hconv)
        if plhandle >= 0
            cid = PL_open_foreign_frame(ld)
            argv = PL_new_term_refs(ld, 3)
            pred = _dde_pred(st, st.FUNCTOR_dde_connect_confirm3)
            if unify_hsz(ld, st, ddeInst, argv + 0, hsz2) &&    # topic
                unify_hsz(ld, st, ddeInst, argv + 1, hsz1) &&    # service
                PL_unify_integer(ld, argv + 2, plhandle)
                PL_call_predicate(gd, ld, st.MODULE_dde, UInt32(1), pred, argv)
            end
            PL_discard_foreign_frame(ld, cid)
        end
        return UInt(0)
    elseif type == XTYP_DISCONNECT
        cid = PL_open_foreign_frame(ld)
        argv = PL_new_term_refs(ld, 1)
        pred = _dde_pred(st, st.FUNCTOR_dde_disconnect1)
        plhandle = findServerHandle(st, hconv)
        if plhandle >= 0 && plhandle < MAX_CONVERSATIONS
            st.server_handle[plhandle + 1] = UInt(0)
        end
        PL_put_integer(ld, argv + 0, plhandle)
        PL_call_predicate(gd, ld, st.MODULE_dde, UInt32(1), pred, argv)
        PL_discard_foreign_frame(ld, cid)
        return UInt(0)
    elseif type == XTYP_EXECUTE
        plhandle = findServerHandle(st, hconv)
        rval = UInt(DDE_FNOTPROCESSED)
        cid = PL_open_foreign_frame(ld)
        argv = PL_new_term_refs(ld, 3)
        pred = _dde_pred(st, st.FUNCTOR_dde_execute3)
        PL_put_integer(ld, argv + 0, plhandle)
        unify_hsz(ld, st, ddeInst, argv + 1, hsz1)
        unify_hdata(ld, st, argv + 2, hData)
        if PL_call_predicate(gd, ld, st.MODULE_dde, UInt32(1), pred, argv)
            rval = UInt(DDE_FACK)
        end
        PL_discard_foreign_frame(ld, cid)
        DdeFreeDataHandle(st.api, hData)
        return rval
    elseif type == XTYP_REQUEST
        data = UInt(0)
        if fmt == CF_UNICODETEXT
            cid = PL_open_foreign_frame(ld)
            argv = PL_new_term_refs(ld, 4)
            pred = _dde_pred(st, st.FUNCTOR_dde_request4)
            plhandle = findServerHandle(st, hconv)
            PL_put_integer(ld, argv + 0, plhandle)
            unify_hsz(ld, st, ddeInst, argv + 1, hsz1)          # topic
            unify_hsz(ld, st, ddeInst, argv + 2, hsz2)          # item
            if PL_call_predicate(gd, ld, st.MODULE_dde, UInt32(1), pred, argv)
                w = PL_get_wchars(ld, argv + 3, CVT_ALL)        # TBD: error handling
                if w !== nothing
                    units = _dde_utf16(w)
                    len = length(units)
                    push!(units, UInt16(0))
                    data = DdeCreateDataHandle(
                        st.api, ddeInst, units, (len + 1) * _DDE_WCHAR_SIZE, hsz2,
                        CF_UNICODETEXT
                    )
                end
            end
            PL_discard_foreign_frame(ld, cid)
        end
        return data
    end
    return UInt(0)
end

# PORT: pl-dde.c dde_init_constants
# DIVERGES: the (name, arity) pairs `lookupProcedure` takes stand for the functors (see the file's DIVERGES).
"Look the module `win_dde` and the five `\$dde_*` functors up, once (pl-dde.c)."
function dde_init_constants(ld::PL_local_data{T}, st::dde_state{T})::Nothing where {T}
    if !st.constants_done                       # no worries if this happens twice
        st.MODULE_dde = lookupModule(_query_gd(ld), mk_sym(T, :win_dde))
        st.FUNCTOR_dde_connect3 = (mk_sym(T, Symbol("\$dde_connect")), 3)
        st.FUNCTOR_dde_connect_confirm3 = (mk_sym(T, Symbol("\$dde_connect_confirm")), 3)
        st.FUNCTOR_dde_disconnect1 = (mk_sym(T, Symbol("\$dde_disconnect")), 1)
        st.FUNCTOR_dde_request4 = (mk_sym(T, Symbol("\$dde_request")), 4)
        st.FUNCTOR_dde_execute3 = (mk_sym(T, Symbol("\$dde_execute")), 3)
        st.constants_done = true
    end
    return nothing
end

# PORT: pl-dde.c dde_uninitialise
# DIVERGES: the closure argument of `PL_thread_at_exit` is gone; the caller runs this at the end of a thread.
"Release the DDEML instance of the thread and clear the functors (pl-dde.c; the `done` flag of `dde_init_constants` stays set)."
function dde_uninitialise(st::dde_state)::Nothing
    ddeInst = st.dde_instance
    if ddeInst != 0
        st.dde_instance = UInt32(0)
        DdeUninitialize(st.api, ddeInst)
    end
    st.FUNCTOR_dde_connect3 = nothing
    st.FUNCTOR_dde_connect_confirm3 = nothing
    st.FUNCTOR_dde_disconnect1 = nothing
    st.FUNCTOR_dde_request4 = nothing
    st.FUNCTOR_dde_execute3 = nothing
    return nothing
end

# PORT: pl-dde.c dde_initialise
# DIVERGES: `DdeInitializeW`'s callback is the seam's (it binds `DdeCallback`); the instance it writes is kept whatever the result.
"The DDEML instance of the thread; created on the first call, 0 (after `dde_error`) when DDEML refuses (pl-dde.c)."
function dde_initialise(ld::PL_local_data{T}, st::dde_state{T})::UInt32 where {T}
    dde_init_constants(ld, st)
    ddeInst = st.dde_instance
    if ddeInst == 0
        rc, ddeInst = DdeInitializeW(st.api, DDE_INITIALIZE_FLAGS)
        if rc == DMLERR_NO_ERROR
            st.dde_instance = ddeInst
            st.thread_exit_registered += 1      # PL_thread_at_exit(dde_uninitialise, NULL, false)
        else
            dde_warning(ld, st, "initialise")
        end
    end
    return ddeInst
end

# PORT: pl-dde.c get_conv_handle
# DIVERGES: answers the handle's index, or `nothing` after the error where the C returns false.
"The index of the open conversation `handle` names, or `nothing` after `type_error(dde_handle, H)` or `existence_error` (pl-dde.c)."
function get_conv_handle(
    ld::PL_local_data{T}, st::dde_state{T}, handle::term_t
)::Union{Nothing, Int} where {T}
    h = PL_get_integer(ld, handle)
    if h === nothing || h < 0 || h >= MAX_CONVERSATIONS
        PL_type_error(ld, "dde_handle", handle)
        return nothing
    end
    if st.conv_handle[h + 1] == 0
        PL_existence_error(ld, "dde_handle", handle)
        return nothing
    end
    return h
end

# PORT: pl-dde.c $dde_register_service as dde_register_service
# DIVERGES: `(ld, st, t0)` with the first argument's term reference `t0` (`A1`, `A2`); `ERR_TYPE, ATOM_bool` is `PL_type_error`'s
# term, the same `type_error(bool, T)`.
"`\$dde_register_service(+Topic, +OnOff)`: register or unregister a DDE service name (pl-dde.c)."
function dde_register_service(
    ld::PL_local_data{T}, st::dde_state{T}, t0::term_t
)::Bool where {T}
    topic, onoff = t0, t0 + 1
    ddeInst = dde_initialise(ld, st)
    ddeInst == 0 && return false
    t = get_hsz(ld, st, ddeInst, topic)
    t === nothing && return false
    a = PL_get_bool(ld, onoff)
    a === nothing && return PL_type_error(ld, "bool", onoff)
    if !a
        rval = DdeNameService(st.api, ddeInst, t, DNS_UNREGISTER)
        DdeFreeStringHandle(st.api, ddeInst, t)
        return rval != 0
    else
        DdeNameService(st.api, ddeInst, t, DNS_REGISTER | DNS_FILTERON) != 0 && return true  # should we free too?
        DdeFreeStringHandle(st.api, ddeInst, t)
        return dde_warning(ld, st, "register_request")
    end
end

# PORT: pl-dde.c open_dde_conversation
# DIVERGES: as `dde_register_service`; the slot is reserved with `~0` (`typemax(UInt)`) under the lock, `goto out` is `@goto out`.
"`open_dde_conversation(+Service, +Topic, -Handle)`: connect to a DDE server; the handle is the slot index (pl-dde.c)."
function open_dde_conversation(
    ld::PL_local_data{T}, st::dde_state{T}, t0::term_t
)::Bool where {T}
    service, topic, handle = t0, t0 + 1, t0 + 2
    Hservice = UInt(0)
    Htopic = UInt(0)
    rc = true
    ddeInst = dde_initialise(ld, st)
    ddeInst == 0 && return false
    h = get_hsz(ld, st, ddeInst, service)
    if h === nothing
        rc = false
        @goto out
    end
    Hservice = h
    h = get_hsz(ld, st, ddeInst, topic)
    if h === nothing
        rc = false
        @goto out
    end
    Htopic = h
    # Establish a connection and get a handle for it
    found = 0
    lock(st.lock)
    try
        for k in 1:MAX_CONVERSATIONS            # Find an open slot
            if st.conv_handle[k] == 0
                st.conv_handle[k] = typemax(UInt)   # reserve it
                found = k
                break
            end
        end
    finally
        unlock(st.lock)
    end
    if found == 0
        rc = PL_error(ld, "", 0, "", ERR_RESOURCE, mk_sym(T, :max_dde_handles))
        @goto out
    end
    st.conv_handle[found] = DdeConnect(st.api, ddeInst, Hservice, Htopic)
    if st.conv_handle[found] == 0
        rc = dde_warning(ld, st, "connect")
        @goto out
    end
    rc = PL_unify_integer(ld, handle, found - 1)
    @label out
    Hservice != 0 && DdeFreeStringHandle(st.api, ddeInst, Hservice)
    Htopic != 0 && DdeFreeStringHandle(st.api, ddeInst, Htopic)
    return rc
end

# PORT: pl-dde.c close_dde_conversation
# DIVERGES: as `dde_register_service`.
"`close_dde_conversation(+Handle)`: disconnect and free the slot (pl-dde.c)."
function close_dde_conversation(
    ld::PL_local_data{T}, st::dde_state{T}, t0::term_t
)::Bool where {T}
    hdl = get_conv_handle(ld, st, t0)
    hdl === nothing && return false
    DdeDisconnect(st.api, st.conv_handle[hdl + 1])
    st.conv_handle[hdl + 1] = UInt(0)
    return true
end

# PORT: pl-dde.c dde_request
# DIVERGES: as `dde_register_service`; the formats are tried in the order `CF_UNICODETEXT`, `CF_TEXT`; an ANSI answer is a string of
# the bytes up to the first 0 (`PL_unify_string_chars`: ISO Latin-1), a Unicode answer one of the units up to the first 0.
"`dde_request(+Handle, +Item, -Value, +Timeout)`: request an item of the server as a string (pl-dde.c)."
function dde_request(ld::PL_local_data{T}, st::dde_state{T}, t0::term_t)::Bool where {T}
    handle, item, value, timeout = t0, t0 + 1, t0 + 2, t0 + 3
    fmts = (CF_UNICODETEXT, CF_TEXT)
    ddeInst = dde_initialise(ld, st)
    ddeInst == 0 && return false
    hdl = get_conv_handle(ld, st, handle)
    hdl === nothing && return false
    Hitem = get_hsz(ld, st, ddeInst, item)
    Hitem === nothing && return false
    tmo = PL_get_long_ex(ld, timeout)
    tmo === nothing && return false
    if tmo <= 0
        tmo = TIMEOUT_VERY_LONG
    end
    Hvalue = UInt(0)
    fmti = 0
    for k in 0:1
        fmti = k
        Hvalue = DdeClientTransaction(
            st.api,
            nothing,
            0,
            st.conv_handle[hdl + 1],
            Hitem,
            fmts[k + 1],
            XTYP_REQUEST,
            tmo
        )
        Hvalue != 0 && break
    end
    DdeFreeStringHandle(st.api, ddeInst, Hitem)
    if Hvalue != 0
        valuedata = DdeAccessData(st.api, Hvalue)
        if valuedata !== nothing
            if fmts[fmti + 1] == CF_TEXT
                n = something(findfirst(==(UInt8(0)), valuedata), length(valuedata) + 1) - 1
                rval = PL_unify_chars(ld, value, PL_STRING, n, valuedata)
            else
                units = _dde_units(valuedata, length(valuedata) ÷ _DDE_WCHAR_SIZE)
                w = _dde_wchars(units, _dde_unitslen(units))
                rval = PL_unify_wchars(ld, value, PL_STRING, length(w), w)
            end
            DdeUnaccessData(st.api, Hvalue)
            return rval
        else
            return dde_warning(ld, st, "access_data")
        end
    else
        return dde_warning(ld, st, "request")
    end
end

# PORT: pl-dde.c dde_execute
# DIVERGES: as `dde_register_service`.
"`dde_execute(+Handle, +Command, +Timeout)`: send a command to the server (pl-dde.c)."
function dde_execute(ld::PL_local_data{T}, st::dde_state{T}, t0::term_t)::Bool where {T}
    handle, command, timeout = t0, t0 + 1, t0 + 2
    ddeInst = dde_initialise(ld, st)
    ddeInst == 0 && return false
    hdl = get_conv_handle(ld, st, handle)
    hdl === nothing && return false
    cmdstr = PL_get_wchars(ld, command, CVT_ALL | CVT_EXCEPTION)
    cmdstr === nothing && return false
    tmo = PL_get_long_ex(ld, timeout)
    tmo === nothing && return false
    if tmo <= 0
        tmo = TIMEOUT_VERY_LONG
    end
    units = _dde_utf16(cmdstr)
    cmdlen = length(units)
    push!(units, UInt16(0))
    data = DdeCreateDataHandle(
        st.api, ddeInst, units, (cmdlen + 1) * _DDE_WCHAR_SIZE, UInt(0), CF_UNICODETEXT
    )
    data == 0 && return dde_warning(ld, st, "dde_execute/3")
    Hvalue = DdeClientTransaction(
        st.api, data, -1, st.conv_handle[hdl + 1], UInt(0), 0, XTYP_EXECUTE, tmo
    )
    Hvalue != 0 && return true
    return dde_warning(ld, st, "execute")
end

# PORT: pl-dde.c dde_poke
# DIVERGES: as `dde_register_service`.
"`dde_poke(+Handle, +Item, +Data, +Timeout)`: send data for an item to the server (pl-dde.c)."
function dde_poke(ld::PL_local_data{T}, st::dde_state{T}, t0::term_t)::Bool where {T}
    handle, item, data, timeout = t0, t0 + 1, t0 + 2, t0 + 3
    ddeInst = dde_initialise(ld, st)
    ddeInst == 0 && return false
    hdl = get_conv_handle(ld, st, handle)
    hdl === nothing && return false
    Hitem = get_hsz(ld, st, ddeInst, item)
    Hitem === nothing && return false
    datastr = PL_get_wchars(ld, data, CVT_ALL | CVT_EXCEPTION)
    datastr === nothing && return false
    tmo = PL_get_long_ex(ld, timeout)
    tmo === nothing && return false
    if tmo <= 0
        tmo = TIMEOUT_VERY_LONG
    end
    units = _dde_utf16(datastr)
    datalen = length(units)
    push!(units, UInt16(0))
    Hvalue = DdeClientTransaction(
        st.api, units, (datalen + 1) * _DDE_WCHAR_SIZE, st.conv_handle[hdl + 1], Hitem,
        CF_UNICODETEXT, XTYP_POKE, tmo
    )
    Hvalue == 0 && return dde_warning(ld, st, "poke")
    return true
end

# PORT: pl-dde.c BeginPredDefs as PL_predicates_from_dde
# DIVERGES: a plain table of (name, arity, function, flags), which no build registers: the functions take the state, so they do not have
# the `_va` shape of `PL_extension`. A Windows build (`__WINDOWS__ && O_DDE`) registers `dde_predicates_va` of src/pl-dde-win.jl, the same
# six in that shape; elsewhere there is no `dde_request/4`. `dde_error_message` of the pin has no entry; the table is upstream's six.
"pl-dde.c's registration table (`BeginPredDefs(dde)`): the six predicates of `library(dde)`."
const PL_predicates_from_dde = (
    ("\$dde_register_service", 2, dde_register_service, 0),
    ("open_dde_conversation", 3, open_dde_conversation, 0),
    ("close_dde_conversation", 1, close_dde_conversation, 0),
    ("dde_request", 4, dde_request, 0),
    ("dde_execute", 3, dde_execute, 0),
    ("dde_poke", 4, dde_poke, 0)
)
