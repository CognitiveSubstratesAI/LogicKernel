# UPSTREAM: swipl-devel packages/clib/win_error.c @ 1bf95202fc6b
# CLASS: code
# UPSTREAM NOTICE: none in packages/clib/win_error.c (licence: the package's)
#
# S13REST1: the last error of a Win32 call as a Prolog error. Upstream includes this file only inside the `__WINDOWS__` branches of files.c
# (files.c:59) and process.c (process.c:861), so all of it is behind `Sys.iswindows()`. Those two branches are not in files.jl and process.jl,
# so nothing calls `win_error` yet. NOT RUN: no Windows build was at hand.
# `win_init_errors` only makes two functor handles; a functor is made here where it is used.

if Sys.iswindows()
    # PORT: win_error.c WinError as clib_WinError
    # DIVERGES: the name is taken by pl-nt.c's (src/pl-nt.jl). Upstream keeps the language that gave a message in a static for the next call; here
    # every call asks in English (`MAKELANGID(LANG_ENGLISH, SUBLANG_ENGLISH_UK)`) and then in the neutral language.
    "The system's message for the last error, as an atom (win_error.c)."
    function clib_WinError(ld::PL_local_data{T})::T where {T}
        id = win32_get_last_error()
        msg = win32_format_message_a(id, LANGID_ENGLISH_UK)
        msg === nothing && (msg = win32_format_message_a(id, LANGID_NEUTRAL_DEFAULT))
        msg === nothing && return mk_sym(T, Symbol("Unknown Windows error"))
        return mk_sym(T, Symbol(String(msg)))
    end

    # PORT: win_error.c win_error
    "Raise `error(system_error(Op, Message), _)` for the last error of the call `op`; false (win_error.c)."
    function win_error(ld::PL_local_data{T}, op::String)::Bool where {T}
        msg = clib_WinError(ld)
        ex = PL_new_term_ref(ld)
        if PL_unify_term(
            _query_gd(ld), ld, ex, PL_FUNCTOR_CHARS, codeunits("error"), 2,
            PL_FUNCTOR_CHARS, codeunits("system_error"), 2,
            PL_CHARS, codeunits(op),
            PL_ATOM, msg,
            PL_VARIABLE
        )
            return PL_raise_exception(ld, ex)
        end
        return false
    end
end
