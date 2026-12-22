# allow-new-artifact: the Windows-only part of the pin's src/pl-main.c (consoleHandlerRoutine, claim_control_c, wmain), read in full from the pin for this file
# UPSTREAM: swipl-devel src/pl-main.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# MAIN, the Windows names (pl-main.c:40-60, 79-116, 141-169; step PLAT20). Upstream compiles them only inside `__WINDOWS__`
# (`O_CTRLC` when the build is not `SWIPL_EPILOG`, `HAVE_WMAIN` always); the kernel runs elsewhere, so the logic is written over a
# SEAM and tested on Linux, as src/pl-nt.jl is (the injected `w`, a NamedTuple of callables):
#   - `w.get_current_thread_id()`                         `GetCurrentThreadId()`, a DWORD;
#   - `w.set_console_ctrl_handler_routine(handler, add)`  `SetConsoleCtrlHandler((PHANDLER_ROUTINE)handler, add)`, answers the BOOL
#                                                         (named apart from pl-nt.jl's `set_console_ctrl_handler(add)`, which is the
#                                                         call with a NULL handler);
#   - `w.w32thread_raise(thread_id, sig)`                 `PL_w32thread_raise(DWORD, int)`, which delivers the signal to the engine
#                                                         of that thread (a console control handler runs on a thread of its own).
# A real Windows build supplies callables that call the system; a test supplies callables that record the call. Nothing here fakes a
# success: a call the seam makes is a call the caller sees.
# The one file static, `main_thread_id`, is a field of the caller-owned `console_ctrl_state` (tools/lint_globals.jl refuses
# module-level mutable state). `wchar_t` is 16 bits on Windows: a wide string is a `Vector{UInt16}`.
# UNVERIFIED (values of the Windows SDK and the CRT, written from memory of the headers, not read from them): `CTRL_C_EVENT`
# (<wincon.h>) is 0; `SIGINT` (<signal.h> of the CRT) is 2.
# `wWinMain` (SWIPL_EPILOG and __WINDOWS__, pl-main.c:177-184) is not written here: no code yet.

"""The value `CTRL_C_EVENT` has in <wincon.h> (UNVERIFIED: not read from a Windows SDK header). The only control event the handler answers."""
const W32_CTRL_C_EVENT = 0
"""The value `SIGINT` has in <signal.h> of the CRT (UNVERIFIED: not read from a Windows header)."""
const W32_SIGINT = 2

# ORIGINAL: the C file static `static DWORD main_thread_id` (pl-main.c:68, zero at the start), owned by the caller.
"The file statics of pl-main.c's console part: `main_thread_id`, the DWORD `claim_control_c` records (0 until it has run)."
mutable struct console_ctrl_state
    main_thread_id::UInt32
end
console_ctrl_state() = console_ctrl_state(UInt32(0))

# ORIGINAL: `(PHANDLER_ROUTINE)consoleHandlerRoutine`, the function pointer the C passes to SetConsoleCtrlHandler. A callable that holds
# the seam and the state: two of them built from the same `w` and `st` are `==`, as the one function address upstream is, so the seam
# can remove the handler that an earlier claim added.
"The `PHANDLER_ROUTINE` of `consoleHandlerRoutine`: calling it with a control event is `consoleHandlerRoutine(w, st, id)`."
struct console_ctrl_handler{W <: NamedTuple}
    w::W
    st::console_ctrl_state
end

# PORT: pl-main.c consoleHandlerRoutine
# DIVERGES: the Win32 call `PL_w32thread_raise` is the seam's `w.w32thread_raise`, and the file static `main_thread_id` is read from the
# caller-owned `st` (see the file header); `DWORD id` is any Integer, `BOOL` is a Bool. Compiled upstream only where `O_CTRLC` is
# defined (`__WINDOWS__` and not `SWIPL_EPILOG`).
"""
    consoleHandlerRoutine(w, st, id) -> Bool

A console control event `id`: for `CTRL_C_EVENT` raise `SIGINT` on the thread `claim_control_c` recorded (`w.w32thread_raise`) and answer
true, so the event is handled; any other event answers false and the next handler is called (pl-main.c).
"""
function consoleHandlerRoutine(w::NamedTuple, st::console_ctrl_state, id::Integer)::Bool
    if id == W32_CTRL_C_EVENT
        w.w32thread_raise(st.main_thread_id, W32_SIGINT)
        return true
    end

    return false
end

# ORIGINAL: the call of the `PHANDLER_ROUTINE` pointer (see `console_ctrl_handler`).
"The console control event `id`, handled by `consoleHandlerRoutine` with the seam and the state of `h`."
(h::console_ctrl_handler)(id::Integer)::Bool = consoleHandlerRoutine(h.w, h.st, id)

# PORT: pl-main.c claim_control_c
# DIVERGES: the Win32 calls are the seam's `w.get_current_thread_id` and `w.set_console_ctrl_handler_routine`; `main_thread_id` is the
# field of the caller-owned `st`. The handler passed is the `console_ctrl_handler` of `w` and `st`. The BOOL answers of the two
# `SetConsoleCtrlHandler` calls are not read, as upstream does not.
"""
    claim_control_c(w, st)

Record the calling thread as the one ^C is raised on, then remove and add the console control handler, so it is the first one called
(handlers are called last-registered-first, and the C runtime's own would otherwise stand in front of it) (pl-main.c).
"""
function claim_control_c(w::NamedTuple, st::console_ctrl_state)::Nothing
    st.main_thread_id = UInt32(w.get_current_thread_id())
    handler = console_ctrl_handler(w, st)
    w.set_console_ctrl_handler_routine(handler, false)
    w.set_console_ctrl_handler_routine(handler, true)
    return nothing
end

# PORT: pl-main.c wmain
# DIVERGES: `wmain` is the `HAVE_WMAIN` branch of `main` (src/pl-main.jl) and is written here as its own body, not as a call to `main`:
# the second `claim_control_c()` sits between `PL_initialise` and `PL_toplevel`, where a call to `main` cannot reach it. The sequence
# is `main`'s (the malloc anchor, the `epilog` flag, the `_main_ended` seam rule of `gd.halt_exit`), with `PL_winitialise!` (src/pl-init.jl:
# the conversion of each wide argument to UTF-8 that the C does inside `PL_winitialise`) for `PL_initialise`. `SWIPL_EPILOG` is the keyword
# `epilog`; `O_CTRLC` is its negation (pl-main.c:53-57: defined only when the build is not an epilog one; a build that predefines it
# differently is not modelled). The database, the local data and the seam are arguments. `wargv` is a vector of wide strings
# (`Vector{UInt16}`), `argc` its length.
"""
    wmain(w, st, gd, ld, wargv; epilog = false) -> Int

The `swipl.exe` entry with a wide argument vector: claim ^C (not in an epilog build), set the `epilog` flag where the build is one,
`PL_winitialise!` (halt with 1 when it fails), claim ^C again to take it back from the C runtime, run `PL_toplevel` and halt with 0 when it
succeeded, else 1; answers the status (pl-main.c).
"""
function wmain(
    w::NamedTuple, st::console_ctrl_state, gd::PL_global_data{T}, ld::PL_local_data{T},
    wargv::AbstractVector{<:AbstractVector{<:Integer}}; epilog::Bool=false
)::Int where {T}
    o_ctrlc = !epilog                           # `#if O_CTRLC` is `!SWIPL_EPILOG`

    if o_ctrlc
        claim_control_c(w, st)                  # also handle ^C during startup
    end

    _PL_tc_malloc_base = force_malloc_dependency()  # upstream's file static of that name

    if epilog
        PL_set_prolog_flag(gd, ld, "epilog", true)
    end

    ok = PL_winitialise!(gd, ld, wargv)         # `#define PL_initialise PL_winitialise`
    _main_ended(gd) && return gd.halt_exited[1]

    if !ok
        PL_halt(gd, ld, 1) || return 1          # the halt went through where upstream's `exit` does not return
    end

    if o_ctrlc
        claim_control_c(w, st)                  # ... and take it back from the CRT
    end

    status = PL_toplevel(gd, ld) ? 0 : 1
    _main_ended(gd) && return gd.halt_exited[1]
    PL_halt(gd, ld, status)

    return status
end
