# UPSTREAM: swipl-devel packages/xpce/src/msw/win_cmdline.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# SYNC 11.0.4: 463ab338b. C shares the file with packages/clib, whose port is packages/clib/process-win.jl of the kernel's module; xpce also
# loads without the kernel, so it has its own. XPCE.jl includes it on Windows only; it calls nothing of Windows and loads everywhere.
#
# Build a Windows command line from the arguments.  Windows programs split the command line using the rules of the C runtime
# (CommandLineToArgvW()): an argument is quoted using "..." if it is empty or contains white space or a ", backslashes are literal unless
# they precede a ", where 2n backslashes give n backslashes and 2n+1 give n backslashes and a literal ".  Batch files (.bat, .cmd) are run
# by cmd.exe, which does not use these rules: there we also quote the metacharacters of cmd.exe and refuse characters that cannot be passed
# safely.

# PORT: win_cmdline.c wbuf
"The command line that grows, without C's 0 at the end. There is no `false` for a memory that is full: Julia raises that error itself."
const wbuf = Vector{Cwchar_t}

# PORT: win_cmdline.c wbuf_add
wbuf_add(b::wbuf, c::Union{Char, Cwchar_t})::Nothing = (push!(b, Cwchar_t(c)); nothing)

# PORT: win_cmdline.c wbuf_add_n
function wbuf_add_n(b::wbuf, c::Char, n::Int)::Nothing
    for _ in 1:n
        wbuf_add(b, c)
    end
    return nothing
end

# ORIGINAL: `wcschr(set, c) != NULL`, which also finds the 0 that ends `set`.
wcschr_win_cmdline(set::String, c::Cwchar_t)::Bool =
    c == 0 || any(x -> Cwchar_t(x) == c, set)

# PORT: win_cmdline.c is_batch_file
"Is `exe`, which has no 0 at its end, a file that cmd.exe runs?"
function is_batch_file(exe::Vector{Cwchar_t})::Bool
    len = length(exe)
    len > 4 || return false
    lower(c) = Cwchar_t('A') <= c <= Cwchar_t('Z') ? c + Cwchar_t(32) : c      # _wcsicmp()
    ext = lower.(exe[(len - 3):len])

    return ext == Cwchar_t['.', 'b', 'a', 't'] || ext == Cwchar_t['.', 'c', 'm', 'd']
end

# PORT: win_cmdline.c add_quoted_arg
"Add the first `len` characters of `s` to `b` as one argument."
function add_quoted_arg(b::wbuf, s::Vector{Cwchar_t}, len::Int, batch::Bool)::Nothing
    needq = len == 0

    for i in 1:len
        c = s[i]

        if c != 0 && wcschr_win_cmdline(" \t\n\v\"", c)
            needq = true
        elseif batch && wcschr_win_cmdline("&|<>^()", c)
            needq = true
        end
    end

    if !needq
        for i in 1:len
            wbuf_add(b, s[i])
        end
        return nothing
    end

    wbuf_add(b, '"')
    i = 1
    while i <= len
        bs = 0

        while i <= len && s[i] == Cwchar_t('\\')
            bs += 1
            i += 1
        end
        if i > len                             # backslashes before closing quote
            wbuf_add_n(b, '\\', bs * 2)
            break
        elseif s[i] == Cwchar_t('"')           # backslashes before a quote
            wbuf_add_n(b, '\\', bs * 2 + 1)
            wbuf_add(b, '"')
            i += 1
        else
            wbuf_add_n(b, '\\', bs)
            wbuf_add(b, s[i])
            i += 1
        end
    end
    return wbuf_add(b, '"')
end

# PORT: win_cmdline.c batch_safe_arg
"""
Characters that cmd.exe interprets also inside "...": quotes end the quoted string, % and ! expand variables, CR and LF end the command.
"""
function batch_safe_arg(s::Vector{Cwchar_t}, len::Int)::Bool
    for i in 1:len
        wcschr_win_cmdline("\"%!\r\n", s[i]) && return false
    end
    return true
end
