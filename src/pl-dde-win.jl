# UPSTREAM: swipl-devel src/pl-dde.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The Windows side of pl-dde.c (S13WIN1): `dde_win32_api`, the seam of src/pl-dde.jl (`dde_api`) whose methods call DDEML (<ddeml.h>,
# user32.dll), the C function pointer of `DdeCallback`, the state of each thread, and `BeginPredDefs(dde)` (pl-dde.c:680-688) as a
# table src/pl-ext.jl registers. The calls are behind `Sys.iswindows()`; the state and the callback's Julia half are not, so a test
# runs them (test/core_lang/test_s13win_dde.jl).
# DIVERGES (file-wide): the statics `conv_handle` and `server_handle` and the lock `L_DDE` are one per process, as upstream's are, and
# `LD->os.dde_instance` one per thread; the module and the functors of `dde_init_constants` are looked up once per thread (each thread
# has a `dde_state` of its own over the shared tables).
# UNVERIFIED: written without a Windows machine.

"`CP_WINUNICODE` of <ddeml.h>."
const DDE_CP_WINUNICODE = Cint(1200)

# ORIGINAL (S13WIN1): what the callback needs beside its arguments. DDEML calls it on the thread that initialised the instance.
# ORIGINAL (S13SA1): the exception a callback was left with, and its backtrace. `CapturedException(e, bt)` is a runtime dispatch: `e` has no
# type in a `catch`. The stack of `current_exceptions` holds it, and is of one type.
"A Julia exception that ended a callback of DDEML, kept until the thread's next `dde_*` predicate throws it."
struct dde_callback_error <: Exception
    stack::Base.ExceptionStack
end
function Base.showerror(io::IO, e::dde_callback_error)
    show(io, e.stack)
    return nothing
end

"The seam of pl-dde.c over DDEML: the engine and state its callback works for, and the callback, held while the instance lives."
mutable struct dde_win32_api{T} <: dde_api
    ld::PL_local_data{T}
    st::Union{Nothing, dde_state{T, dde_win32_api{T}}}
    callback::Union{Nothing, Base.CFunction}
    failure::Union{Nothing, dde_callback_error}
end

"The state of pl-dde.c for the engine `ld` over the conversation tables and the lock given, which the threads share."
function dde_win32_state(
    ld::PL_local_data{T}, conv_handle::Vector{UInt}, server_handle::Vector{UInt},
    lock::ReentrantLock
)::dde_state{T, dde_win32_api{T}} where {T}
    api = dde_win32_api{T}(ld, nothing, nothing, nothing)
    st = dde_state{T, dde_win32_api{T}}(
        api, conv_handle, server_handle, lock, UInt32(0), false, 0, nothing, nothing,
        nothing,
        nothing, nothing, nothing
    )
    api.st = st
    return st
end

# ORIGINAL (S13WIN1): the body of the C callback. A Julia exception must not unwind the frames of DDEML: it is kept in `api.failure`,
# the callback answers 0, and the next `dde_*` predicate of the thread throws it (`_dde_call`).
"`DdeCallback` for the engine of `api`, called by DDEML (pl-dde.c)."
function dde_win32_callback(
    api::dde_win32_api{T}, type::UInt32, fmt::UInt32, hconv::UInt, hsz1::UInt, hsz2::UInt,
    hData::UInt, dwData1::UInt, dwData2::UInt
)::UInt where {T}
    st = api.st
    st === nothing && return UInt(0)
    try
        return DdeCallback(
            api.ld, st, Int(type), Int(fmt), hconv, hsz1, hsz2, hData, dwData1, dwData2
        )
    catch
        api.failure = dde_callback_error(current_exceptions())
        return UInt(0)
    end
end

# ORIGINAL (S13WIN1): a predicate of pl-dde.c for the state `st`. `at_exit(st)` is `PL_thread_at_exit(dde_uninitialise, NULL, false)`,
# which `dde_initialise` counts in `thread_exit_registered`.
"Run the predicate `f(ld, st, t0)`; register the thread's exit function when it made the DDEML instance."
function _dde_call(
    f::F, ld::PL_local_data{T}, st::dde_state{T, dde_win32_api{T}}, t0::term_t, at_exit::G
)::foreign_t where {F, G, T}
    n = st.thread_exit_registered
    rc = f(ld, st, t0)
    st.thread_exit_registered > n && at_exit(st)
    failure = st.api.failure
    if failure !== nothing
        st.api.failure = nothing
        throw(failure)
    end
    return rc ? FTRUE : FFALSE
end

@static if Sys.iswindows()
    # ── DDEML ─────────────────────────────────────────────

    function DdeGetLastError(api::dde_win32_api, inst::UInt32)::Int
        return Int(ccall((:DdeGetLastError, "user32"), stdcall, UInt32, (UInt32,), inst))
    end
    function DdeQueryStringW(
        api::dde_win32_api, inst::UInt32, hsz::UInt, cchmax::Int
    )::Tuple{Int, Vector{UInt16}}
        buf = zeros(UInt16, cchmax)
        len = ccall(
            (:DdeQueryStringW, "user32"), stdcall, UInt32,
            (UInt32, UInt, Ptr{UInt16}, UInt32, Cint), inst, hsz,
            cchmax == 0 ? C_NULL : buf,
            cchmax, DDE_CP_WINUNICODE
        )
        return (Int(len), buf)
    end
    function DdeCreateStringHandleW(
        api::dde_win32_api, inst::UInt32, units::Vector{UInt16}
    )::UInt
        return ccall(
            (:DdeCreateStringHandleW, "user32"), stdcall, UInt, (UInt32, Ptr{UInt16}, Cint),
            inst, units, DDE_CP_WINUNICODE
        )
    end
    function DdeFreeStringHandle(api::dde_win32_api, inst::UInt32, hsz::UInt)::Nothing
        ccall(
            (:DdeFreeStringHandle, "user32"), stdcall, WIN_BOOL, (UInt32, UInt), inst, hsz
        )
        return nothing
    end
    function DdeGetData(
        api::dde_win32_api, data::UInt, cbmax::Int
    )::Tuple{Int, Vector{UInt8}}
        buf = zeros(UInt8, cbmax)
        len = ccall(
            (:DdeGetData, "user32"), stdcall, UInt32, (UInt, Ptr{UInt8}, UInt32, UInt32),
            data,
            cbmax == 0 ? C_NULL : buf, cbmax, 0
        )
        return (Int(len), buf)
    end
    function DdeInitializeW(
        api::dde_win32_api{T}, flags::UInt32
    )::Tuple{Int, UInt32} where {T}
        f =
            (type, fmt, hconv, hsz1, hsz2, hData, d1, d2) ->
                dde_win32_callback(api, type, fmt, hconv, hsz1, hsz2, hData, d1, d2)
        cb = @cfunction(
            $f, UInt, (UInt32, UInt32, UInt, UInt, UInt, UInt, UInt, UInt)
        )
        api.callback = cb                                           # rooted while DDEML can call it
        inst = Ref{UInt32}(0)
        rc = ccall(
            (:DdeInitializeW, "user32"), stdcall, UInt32,
            (Ptr{UInt32}, Ptr{Cvoid}, UInt32, UInt32), inst, cb, flags, 0
        )
        return (Int(rc), inst[])
    end
    function DdeUninitialize(api::dde_win32_api, inst::UInt32)::Nothing
        ccall((:DdeUninitialize, "user32"), stdcall, WIN_BOOL, (UInt32,), inst)
        api.callback = nothing
        return nothing
    end
    function DdeNameService(api::dde_win32_api, inst::UInt32, hsz::UInt, flags::Int)::UInt
        return ccall(
            (:DdeNameService, "user32"), stdcall, UInt, (UInt32, UInt, UInt, UInt32), inst,
            hsz,
            0, flags
        )
    end
    function DdeConnect(
        api::dde_win32_api, inst::UInt32, hservice::UInt, htopic::UInt
    )::UInt
        return ccall(
            (:DdeConnect, "user32"), stdcall, UInt, (UInt32, UInt, UInt, Ptr{Cvoid}), inst,
            hservice, htopic, C_NULL
        )
    end
    function DdeDisconnect(api::dde_win32_api, hconv::UInt)::Nothing
        ccall((:DdeDisconnect, "user32"), stdcall, WIN_BOOL, (UInt,), hconv)
        return nothing
    end
    # `pData` is a text, a data handle (with `cb` -1) or NULL
    function DdeClientTransaction(
        api::dde_win32_api, data::Union{Nothing, UInt, Vector{UInt16}}, cb::Int,
        hconv::UInt,
        hitem::UInt, fmt::Int, xtype::Int, tmo::Int
    )::UInt
        result = Ref{UInt32}(0)
        GC.@preserve data begin
            p = if data === nothing
                C_NULL
            elseif data isa UInt
                Ptr{Cvoid}(data)
            else
                Ptr{Cvoid}(pointer(data))
            end
            return ccall(
                (:DdeClientTransaction, "user32"), stdcall, UInt,
                (Ptr{Cvoid}, UInt32, UInt, UInt, UInt32, UInt32, UInt32, Ptr{UInt32}), p,
                cb % UInt32, hconv, hitem, fmt, xtype, tmo % UInt32, result
            )
        end
    end
    function DdeAccessData(api::dde_win32_api, hdata::UInt)::Union{Nothing, Vector{UInt8}}
        len = Ref{UInt32}(0)
        p = ccall(
            (:DdeAccessData, "user32"), stdcall, Ptr{UInt8}, (UInt, Ptr{UInt32}), hdata, len
        )
        p == C_NULL && return nothing
        return copy(unsafe_wrap(Vector{UInt8}, p, Int(len[])))
    end
    function DdeUnaccessData(api::dde_win32_api, hdata::UInt)::Nothing
        ccall((:DdeUnaccessData, "user32"), stdcall, WIN_BOOL, (UInt,), hdata)
        return nothing
    end
    function DdeCreateDataHandle(
        api::dde_win32_api, inst::UInt32, units::Vector{UInt16}, cb::Int, hitem::UInt,
        fmt::Int
    )::UInt
        return ccall(
            (:DdeCreateDataHandle, "user32"), stdcall, UInt,
            (UInt32, Ptr{UInt16}, UInt32, UInt32, UInt, UInt32, UInt32), inst, units, cb, 0,
            hitem, fmt, 0
        )
    end
    function DdeFreeDataHandle(api::dde_win32_api, hdata::UInt)::Nothing
        ccall((:DdeFreeDataHandle, "user32"), stdcall, WIN_BOOL, (UInt,), hdata)
        return nothing
    end
    WinError(api::dde_win32_api)::String = WinError()

    # ── the process state and the predicates ───────────────────────────

    "`conv_handle` of pl-dde.c, the conversations this process opened."
    const DDE_CONV_HANDLE = zeros(UInt, MAX_CONVERSATIONS)
    "`server_handle` of pl-dde.c, the conversations opened with this process."
    const DDE_SERVER_HANDLE = zeros(UInt, MAX_CONVERSATIONS)
    "The lock `L_DDE`."
    const DDE_LOCK = ReentrantLock()
    "The `dde_state` of each engine that used DDE, until its thread ends."
    const DDE_STATES = IdDict{PL_local_data, dde_state}()

    "The state of pl-dde.c for the engine `ld`, made on its first use."
    function dde_state_of(ld::PL_local_data{T})::dde_state{T, dde_win32_api{T}} where {T}
        st = lock(DDE_LOCK) do
            get!(DDE_STATES, ld) do
                dde_win32_state(ld, DDE_CONV_HANDLE, DDE_SERVER_HANDLE, DDE_LOCK)
            end
        end
        return st::dde_state{T, dde_win32_api{T}}
    end

    # ORIGINAL (S13WIN1): the function `PL_thread_at_exit` is given.
    "Run `dde_uninitialise` for the engine `ld` and forget its state."
    function dde_thread_exit(
        gd::PL_global_data{T}, ld::PL_local_data{T}, closure
    )::Nothing where {T}
        dde_uninitialise(dde_state_of(ld))
        lock(() -> delete!(DDE_STATES, ld), DDE_LOCK)
        return nothing
    end

    # ORIGINAL (S13WIN1): the foreign call shape of the six predicates of `PL_predicates_from_dde` (src/pl-dde.jl).
    for f in (
        :dde_register_service, :open_dde_conversation, :close_dde_conversation,
        :dde_request,
        :dde_execute, :dde_poke
    )
        @eval function $(Symbol(:pl_, f, :_va))(
            ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
        )::foreign_t where {T}
            return _dde_call(
                $f, ld, dde_state_of(ld), PL__t0,
                st -> PL_thread_at_exit(_query_gd(ld), ld, dde_thread_exit, nothing, false)
            )
        end
    end

    "The predicates of pl-dde.c a Windows build registers (`BeginPredDefs(dde)`)."
    const dde_predicates_va = (
        PL_extension(
            "\$dde_register_service", 2, pl_dde_register_service_va, PL_FA_VARARGS
        ),
        PL_extension(
            "open_dde_conversation", 3, pl_open_dde_conversation_va, PL_FA_VARARGS
        ),
        PL_extension(
            "close_dde_conversation", 1, pl_close_dde_conversation_va, PL_FA_VARARGS
        ),
        PL_extension("dde_request", 4, pl_dde_request_va, PL_FA_VARARGS),
        PL_extension("dde_execute", 3, pl_dde_execute_va, PL_FA_VARARGS),
        PL_extension("dde_poke", 4, pl_dde_poke_va, PL_FA_VARARGS)
    )
end
