# ORIGINAL: (S13SHELL) starting a child with `posix_spawn` and collecting it with `waitpid`, the calls that `System` (pl-os.c),
# `Sopen_pipe` (pl-stream.c: `popen`) and library(process) (packages/clib/process.c) share. Upstream uses `fork`/`execve`, `popen` and
# `posix_spawn`; the kernel runs in a Julia process with several threads, and libuv, which reaps only the children of its own
# handles, leaves these to `_waitpid`.
# THE CHILD'S SIGNALS: its signal mask is empty (`POSIX_SPAWN_SETSIGMASK`): Julia blocks signals in its threads, which `fork` and
# `popen` would hand on. Ignored signals stay ignored, as over `execve` (`SIGPIPE`, which Julia and swipl both ignore), but
# `SIGTRAP`, which Julia ignores and swipl does not: it is the default in the child.

const _PROC_WNOHANG = Cint(1)
const _PROC_EINTR = 4
const _PROC_O_RDWR = Cint(2)
const _PROC_SIGTRAP = Cint(5)                           # SIGTRAP: Linux and macOS
const _PROC_SPAWN_SETSID = Cshort(os_number_ex(:POSIX_SPAWN_SETSID))
const _PROC_SPAWN_SETSIGDEF = Cshort(0x04)              # POSIX_SPAWN_SETSIGDEF: Linux and macOS
const _PROC_SPAWN_SETSIGMASK = Cshort(0x08)             # POSIX_SPAWN_SETSIGMASK: Linux and macOS

# ORIGINAL (S13SHELL): `posix_spawn_file_actions_init` of a new `posix_spawn_file_actions_t`.
"New, empty file actions; destroy them with `_file_actions_destroy`."
function _file_actions()::Vector{UInt64}
    fa = zeros(UInt64, 128)                             # posix_spawn_file_actions_t
    ccall((:posix_spawn_file_actions_init, LIBC), Cint, (Ptr{UInt64},), fa)
    return fa
end

# ORIGINAL (S13SHELL)
"`posix_spawn_file_actions_destroy`."
function _file_actions_destroy(fa::Vector{UInt64})::Nothing
    ccall((:posix_spawn_file_actions_destroy, LIBC), Cint, (Ptr{UInt64},), fa)
    return nothing
end

# ORIGINAL (S13SHELL): the attributes of a child: an empty signal mask, `flags`, and the default action for `SIGTRAP` and `sigdefault`
# (0: no other).
"New spawn attributes with an empty signal mask; destroy them with `_spawnattr_destroy`."
function _spawnattr(flags::Cshort=Cshort(0), sigdefault::Int=0)::Vector{UInt64}
    attr = zeros(UInt64, 128)                           # posix_spawnattr_t
    set = zeros(UInt64, 16)                             # sigset_t
    ccall((:posix_spawnattr_init, LIBC), Cint, (Ptr{UInt64},), attr)
    flags |= _PROC_SPAWN_SETSIGMASK
    ccall((:sigemptyset, LIBC), Cint, (Ptr{UInt64},), set)
    ccall((:posix_spawnattr_setsigmask, LIBC), Cint, (Ptr{UInt64}, Ptr{UInt64}), attr, set)
    flags |= _PROC_SPAWN_SETSIGDEF
    ccall((:sigaddset, LIBC), Cint, (Ptr{UInt64}, Cint), set, _PROC_SIGTRAP)
    sigdefault == 0 || ccall((:sigaddset, LIBC), Cint, (Ptr{UInt64}, Cint), set, sigdefault)
    ccall(
        (:posix_spawnattr_setsigdefault, LIBC), Cint, (Ptr{UInt64}, Ptr{UInt64}), attr, set
    )
    ccall((:posix_spawnattr_setflags, LIBC), Cint, (Ptr{UInt64}, Cshort), attr, flags)
    return attr
end

# ORIGINAL (S13SHELL)
"`posix_spawnattr_destroy`."
function _spawnattr_destroy(attr::Vector{UInt64})::Nothing
    ccall((:posix_spawnattr_destroy, LIBC), Cint, (Ptr{UInt64},), attr)
    return nothing
end

# ORIGINAL (S13CPROC): a C `char **`: the pointers into `v`, closed by NULL.
"The argument vector of the NUL-closed byte vectors `v`; `v` must be preserved while it is used."
function _cstrings(v::Vector{Vector{UInt8}})::Vector{Ptr{UInt8}}
    p = Ptr{UInt8}[pointer(s) for s in v]
    push!(p, Ptr{UInt8}(0))
    return p
end

# ORIGINAL (S13SHELL): `posix_spawn(&pid, path, &file_actions, &attr, argv, envp)`.
"""
`posix_spawn` of the program `path` (closed by NUL, searched in no `PATH`) with the NUL-closed `argv` and environment `env`,
`nothing` the process's `environ`: 0 with the child in `pid`, or the error number.
"""
function _posix_spawn(
    pid::Ref{Cint}, path::Vector{UInt8}, fa::Vector{UInt64}, attr::Vector{UInt64},
    argv::Vector{Vector{UInt8}}, env::Union{Nothing, Vector{Vector{UInt8}}}
)::Cint
    ev = env === nothing ? Vector{UInt8}[] : env
    environ = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    return GC.@preserve path argv ev begin
        av = _cstrings(argv)
        envv = _cstrings(ev)
        GC.@preserve envv begin
            envp = env === nothing ? environ : pointer(envv)
            ccall((:posix_spawn, LIBC), Cint,
                (Ref{Cint}, Ptr{UInt8}, Ptr{UInt64}, Ptr{UInt64}, Ptr{Ptr{UInt8}},
                    Ptr{Ptr{UInt8}}),
                pid, path, fa, attr, av, envp)
        end
    end
end

# ORIGINAL (S13SHELL): the NUL-closed bytes of a text for `_posix_spawn`.
"The bytes of `s`, closed by NUL."
_cbytes(s::AbstractString)::Vector{UInt8} = push!(Vector{UInt8}(codeunits(s)), 0x00)

# ORIGINAL (S13SHELL): `pipe2(fd, O_CLOEXEC)`, as glibc's `popen` makes its pipe; macOS has no `pipe2`.
"A pipe whose two ends are closed on exec: the read end, the write end and 0, or the error number."
function _pipe_cloexec()::Tuple{Cint, Cint, Int}
    fd = zeros(Cint, 2)
    @static if Sys.isapple()
        ccall((:pipe, LIBC), Cint, (Ptr{Cint},), fd) == 0 ||
            return (Cint(-1), Cint(-1), Int(Libc.errno()))
        for f in fd
            _c_fcntl(f, 2, 1)                           # F_SETFD, FD_CLOEXEC
        end
    else
        flag = Cint(os_number_ex(:O_CLOEXEC))
        ccall((:pipe2, LIBC), Cint, (Ptr{Cint}, Cint), fd, flag) == 0 ||
            return (Cint(-1), Cint(-1), Int(Libc.errno()))
    end
    return (fd[1], fd[2], 0)
end

# ORIGINAL (S13CPROC): `waitpid(pid, &status, options)`: the result, the status and the errno.
# A call that would wait asks again after 1 ms, then up to `S_SIGNAL_SLICE` ms (S13STUCK): `waitpid(2)` that blocks holds the Julia thread, which
# the other Prolog threads need, and no OS signal ends it. A signal pending for `ld` is its EINTR. The pause is `Pause`'s wait on the clock
# thread (S13IOWAIT), not `sleep`, whose `Timer` does not fire while thread 1 is inside a C call.
"`waitpid` of `pid`; `ld` is the engine whose signals end the wait."
function _waitpid(
    pid::Cint, options::Cint, ld::Union{Nothing, PL_local_data}=nothing
)::Tuple{Int, Int, Int}
    status = Ref{Cint}(0)
    pause = 1
    cond::Union{Nothing, Threads.Condition} = nothing        # made at the first pause
    while true
        # waitpid(pid, &status, options)
        r = @ccall waitpid(
            pid::Cint, status::Ref{Cint}, (options | _PROC_WNOHANG)::Cint
        )::Cint
        r == -1 && return (-1, Int(status[]), Int(Libc.errno()))
        (r != 0 || (options & _PROC_WNOHANG) != 0) && return (Int(r), Int(status[]), 0)
        ld !== nothing && S__signalled(ld) && return (-1, 0, Int(_PROC_EINTR))
        c = cond === nothing ? Threads.Condition() : cond
        cond = c
        lock(c)
        try
            _pause_wait(c, pause / 1000)
        finally
            unlock(c)
        end
        pause = min(2 * pause, S_SIGNAL_SLICE)
    end
end

# ORIGINAL (S13CPROC): the C's `extern char **environ`.
"A copy of the entries of the process environment."
function _process_environ()::Vector{Vector{UInt8}}
    @static if Sys.iswindows()                          # GetEnvironmentStringsW
        return _win_environ()
    end
    out = Vector{UInt8}[]
    e = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
    e == C_NULL && return out
    i = 1
    while true
        p = unsafe_load(e, i)
        p == C_NULL && break
        n = Int(ccall(:strlen, Csize_t, (Ptr{UInt8},), p))
        push!(out, unsafe_wrap(Array, p, n; own=false)[1:n])
        i += 1
    end
    return out
end

# ORIGINAL (S13PKGREF): the name of the terminal of `fd`, closed by NUL; `nothing` when it has none.
"The path of the terminal that `fd` is open on, or `nothing`."
function _ttyname(fd::Cint)::Union{Nothing, Vector{UInt8}}
    buf = zeros(UInt8, 4096)
    rc = ccall((:ttyname_r, LIBC), Cint, (Cint, Ptr{UInt8}, Csize_t), fd, buf, length(buf))
    rc == 0 || return nothing
    return buf[1:(findfirst(==(0x00), buf)::Int)]
end
