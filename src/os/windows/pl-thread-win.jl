# UPSTREAM: swipl-devel src/pl-thread.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-thread.h @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2026, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13PLAT2: the `__WINDOWS__` arms of pl-thread.c: the id and the CPU time of an OS thread, and the signal to a thread by its Windows id.
# `PL_w32thread_raise` and `_filetime_seconds` need no Windows; the rest is behind `Sys.iswindows()`. The numbers were read in the
# mingw-w64 headers (<winnt.h>, <winuser.h>). NOT RUN on Windows.

# PORT: pl-thread.h WM_SIGNALLED
"The message that wakes a thread for a signal: `WM_USER+4201` (pl-thread.h)."
const WM_SIGNALLED = 0x0400 + 4201

# PORT: pl-thread.c PL_w32thread_raise
# DIVERGES: `post(id, message)` is `PostThreadMessage(id, message, 0, 0)`.
"Raise the signal `sig` in the thread with the Windows id `id`: false for no signal number or no such thread (pl-thread.c)."
function PL_w32thread_raise(
    post::F, gd::PL_global_data{T}, id::Int, sig::Int
)::Bool where {F, T}
    IS_VALID_SIGNAL(sig) || return false                        # illegal signal
    PL_LOCK(gd, L_THREAD)
    found = nothing
    try
        for i in 1:(gd.thread.highest_id)
            info = gd.thread.infos[i]
            info === nothing && continue
            info.has_tid && info.tid == id || continue
            found = info.thread_data
            found === nothing || break
        end
    finally
        PL_UNLOCK(gd, L_THREAD)
    end
    found === nothing && return false                           # can't find thread
    ld = found::PL_local_data{T}
    if pendingSignal(ld, sig) != 0
        @atomic ld.gc.sig_forced = sig                          # LD->signal.forced = sig
    else
        raiseSignal(ld, sig)
    end
    post(id, WM_SIGNALLED)
    return true
end

"The seconds of a `FILETIME` as `(high, low)`: units of 100 ns (pl-thread.c `ThreadCPUTime`)."
_filetime_seconds(hi::UInt32, lo::UInt32)::Float64 =
    Float64(hi) * (4294967296.0 * 1.0e-7) + Float64(lo) * 1.0e-7

"`THREAD_ALL_ACCESS` of <winnt.h> since Vista."
const WIN32_THREAD_ALL_ACCESS = UInt32(0x000f0000 | 0x00100000 | 0xffff)

if Sys.iswindows()
    "`PostThreadMessage(id, message, 0, 0L)`."
    win32_post_thread_message(id::Int, message::Int)::Bool =
        (@ccall "user32".PostThreadMessageW(
            id::UInt32, message::UInt32, 0::UInt, 0::Int
        )::WIN_BOOL) != 0

    # DIVERGES: a cut in the middle of a UTF-8 sequence leaves U+FFFD.
    "`SetThreadDescription(GetCurrentThread(), name)` of the UTF-8 bytes `name`; whether the system took it."
    function win32_set_thread_description(name::Vector{UInt8})::Bool
        wide = _win32_z(_win32_w(String(copy(name))))
        rc = @ccall "kernel32".SetThreadDescription(
            (@ccall "kernel32".GetCurrentThread()::Ptr{Cvoid})::Ptr{Cvoid},
            wide::Ptr{UInt16}
        )::Int32                                                # HRESULT
        return rc >= 0
    end

    PL_w32thread_raise(gd::PL_global_data, id::Int, sig::Int)::Bool =
        PL_w32thread_raise(win32_post_thread_message, gd, id, sig)

    # PORT: pl-thread.c get_windows_thread
    "A handle of the OS thread `tid`, C_NULL when it has none (pl-thread.c)."
    get_windows_thread(tid::Int)::Ptr{Cvoid} = @ccall "kernel32".OpenThread(
        WIN32_THREAD_ALL_ACCESS::UInt32, 0::WIN_BOOL, tid::UInt32
    )::Ptr{Cvoid}

    # PORT: pl-thread.c ThreadCPUTime as thread_cpu_time_nt
    "The user or kernel CPU seconds of the OS thread `tid`; 0.0 when they cannot be had (pl-thread.c)."
    function thread_cpu_time_nt(tid::Int, which::Int)::Float64
        h = get_windows_thread(tid)
        h == C_NULL && return 0.0
        t = zeros(UInt32, 8)                                    # created, exited, kernel, user: low, high
        rc = GC.@preserve t @ccall "kernel32".GetThreadTimes(
            h::Ptr{Cvoid}, pointer(t, 1)::Ptr{UInt32}, pointer(t, 3)::Ptr{UInt32},
            pointer(t, 5)::Ptr{UInt32}, pointer(t, 7)::Ptr{UInt32}
        )::WIN_BOOL
        win32_close_handle(h)                                   # close_windows_thread(win_thread)
        rc == 0 && return 0.0
        at = which == CPU_SYSTEM ? 5 : 7
        return _filetime_seconds(t[at + 1], t[at])
    end
end
