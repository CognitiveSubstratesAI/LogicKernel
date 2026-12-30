# UPSTREAM: swipl-devel packages/clib/unix.c @ ed3593ebb246
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2015, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13CUNIX (packages/clib/unix.c): the foreign half of library(unix): fork_/1, exec/1, wait/2, kill/2, pipe/2,
# dup/2, detach_IO/1, environ/1, prctl/1 and sysconf/1, registered by `install_unix` when
# `use_foreign_library(foreign(unix))` runs through `call_shared_object_function/2` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) the build's tests are those of Linux and macOS, which both have setsid(2) and sysconf(3): the `TIOCNOTTY` branch and the one without
#       sysconf are compiled on neither; macOS has `_NSGetEnviron` and no prctl(2) (the names libSystem.tbd of its SDK exports);
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) `fork_/1` is refused by name after its flush: the kernel runs in a Julia process with several threads,
#       and a forked child has only the calling one, so the child cannot continue to run Julia;
#   (5) the constants of <sys/wait.h>, <sys/prctl.h> and <unistd.h> are glibc's values on Linux; on macOS those of the headers Apple publishes
#       (xnu bsd/sys/wait.h, Libc include/unistd.h).

# ── fork / exec / wait / kill ─────────────────────────────────────────────────────────────────────

# PORT: unix.c name_to_stream
# DIVERGES: NULL is `nothing`.
"The stream the alias `name` names, or `nothing` (unix.c)."
function name_to_stream(
    ld::PL_local_data{T}, name::String
)::Union{Nothing, IOSTREAM} where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, mk_sym(T, Symbol(name)))
    return PL_get_stream_handle(ld, t)
end

# PORT: unix.c flush_stream
# DIVERGES: a NULL stream is not released (upstream passes it to `PL_release_stream`).
"Flush the stream of the alias `name` (unix.c)."
function flush_stream(ld::PL_local_data{T}, name::String)::Nothing where {T}
    s = name_to_stream(ld, name)
    if s !== nothing
        Sflush(s)
        PL_release_stream(ld, s)
    end
    return nothing
end

# PORT: unix.c pl_fork as pl_fork_1_va
# (PL_register_foreign("fork_", 1, pl_fork, 0))
# DIVERGES: (2) varargs; (4) refused after the flush: `fork(2)`, `resource_error(memory)` and the child's
# `set_prolog_flag(pid)` are not reached.
"`fork_(-Pid)`: flush `user_output`, then refuse (unix.c)."
function pl_fork_1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    flush_stream(ld, "user_output")                             # general call to flush all IO?
    throw(
        NotPortedError{T}(
            mk_sym(T, :fork_), "fork/1 (unix.c pl_fork)",
            "S13CUNIX: fork(2) of a Julia process with several threads leaves a child that cannot continue"
        )
    )
end

# ORIGINAL (S13DIVCLIB2): <signal.h> `SIG_SETMASK` (glibc).
"`SIG_SETMASK` of <signal.h>."
const _SIG_SETMASK = Cint(os_number_ex(:SIG_SETMASK))

# ORIGINAL (S13DIVCLIB2): Julia blocks SIGINT, SIGTERM, SIGQUIT and SIGUSR1 in every thread, and a mask outlives `execvp`:
# the program would not end at a SIGTERM. swipl's mask is empty.
"`execvp(argv[1], argv)` with an empty signal mask; the `errno` when it returns."
function _execvp(argv::Vector{String})::Int
    mask = zeros(UInt64, 16)                                    # sigset_t
    old = zeros(UInt64, 16)
    ccall((:sigemptyset, LIBC), Cint, (Ptr{UInt64},), mask)
    ccall((:pthread_sigmask, LIBC), Cint, (Cint, Ptr{UInt64}, Ptr{UInt64}),
        _SIG_SETMASK, mask, old)
    # execvp(argv[0], argv);
    ccall((:execvp, LIBC), Cint, (Ptr{UInt8}, Ptr{Ptr{UInt8}}), argv[1], argv)
    err = Int(Libc.errno())
    ccall((:pthread_sigmask, LIBC), Cint, (Cint, Ptr{UInt64}, Ptr{UInt64}),
        _SIG_SETMASK, old, C_NULL)
    return err
end

# PORT: unix.c pl_exec as pl_exec1_va
# (PL_register_foreign("exec", 1, pl_exec, 0))
# DIVERGES: (2) varargs; the argument vector is a `Vector{String}` that the garbage collector frees
# (`free_argv`); `ccall` adds its closing NULL.
"`exec(+Command)`: replace the process by the program that the name and arguments of `Command` give (unix.c)."
function pl_exec1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    cmd = PL__t0
    na = PL_get_name_arity(ld, cmd)

    if na !== nothing
        name, argc = na
        a = PL_new_term_ref(ld)
        argv = String[_term_atom_text(ld, name)]

        for i in 1:argc
            s = nothing
            if PL_get_arg(ld, i, cmd, a)
                s = PL_get_chars(ld, a, UInt32(CVT_ALL | REP_MB))
            end
            if s === nothing
                return if pl_error(
                    ld, CLIB_ERR_ARGTYPE, i, a, "atomic"; pred="exec", arity=1
                )
                    FTRUE
                else
                    FFALSE
                end
            end
            push!(argv, String(copy(s)))
        end

        err = _execvp(argv)
        return if pl_error(
            ld, CLIB_ERR_ERRNO, err, "execute", "command", cmd; pred="exec", arity=1
        )
            FTRUE
        else
            FFALSE
        end
    end

    return if pl_error(ld, CLIB_ERR_ARGTYPE, 1, cmd, "compound"; pred="exec", arity=1)
        FTRUE
    else
        FFALSE
    end
end

# ORIGINAL (S13CUNIX): the three status tests of <sys/wait.h> (glibc), and `errno.h`'s EINTR.
"`EINTR` of errno.h."
const CLIB_EINTR = 4

# ORIGINAL (S13CUNIX): <sys/wait.h> `WIFEXITED`.
"Whether the status of `waitpid` says the child exited."
_wifexited(status::Int)::Bool = (status & 0x7f) == 0
# ORIGINAL (S13CUNIX): <sys/wait.h> `WIFSIGNALED`.
"Whether the status of `waitpid` says a signal ended the child."
_wifsignaled(status::Int)::Bool = (status & 0x7f) != 0 && (status & 0x7f) != 0x7f
# ORIGINAL (S13CUNIX): <sys/wait.h> `WIFSTOPPED`; macOS's (xnu bsd/sys/wait.h:151) leaves out 0x13, the code of a continued child.
"Whether the status of `waitpid` says the child is stopped."
_wifstopped(status::Int, apple::Bool=Sys.isapple())::Bool =
    apple ? (status & 0x7f) == 0x7f && (status >> 8) != 0x13 : (status & 0xff) == 0x7f

# PORT: unix.c pl_wait as pl_wait2_va
# (PL_register_foreign("wait", 2, pl_wait, 0))
# DIVERGES: (2) varargs; `PL_unify_term` of the status is `PL_unify_functor` and then its one argument. The wait is that of
# process.jl: another thread can collect garbage meanwhile.
"`wait(?Pid, -Status)`: wait for a child process (unix.c)."
function pl_wait2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Pid, Status = PL__t0, PL__t0 + 1
    status = 0
    pid = -1

    if PL_is_variable(ld, Pid)
        pid = -1
    else
        pid_i = PL_get_integer_ex(ld, Pid)
        pid_i === nothing && return FFALSE
        if !(typemin(Cint) <= pid_i <= typemax(Cint))           # PL_get_integer_ex() of an `int`
            int_range_error(ld, Pid, mk_sym(T, :int), false)    # SYNC: 10.1.21
            return FFALSE
        end
        if pid_i <= 0
            return PL_domain_error(ld, "process_id", Pid) ? FTRUE : FFALSE
        end
        pid = pid_i
    end

    err = 0
    while true
        # pid = waitpid(pid, &status, 0);
        rc, status, err = _waitpid(Cint(pid), Cint(0), ld)
        if rc == -1 && err == CLIB_EINTR
            PL_handle_signals(ld) < 0 && return FFALSE
        else
            pid = rc                                            # do not lose pid on EINTR (SYNC: 10.1.21)
            break
        end
    end

    if pid == -1
        return if pl_error(
            ld, CLIB_ERR_ERRNO, err, "wait", "process", Pid; pred="wait", arity=2
        )
            FTRUE
        else
            FFALSE
        end
    end

    if PL_unify_integer(ld, Pid, pid)
        st = status
        if _wifexited(st)
            return _unify_status(ld, Status, :exited, (st >> 8) & 0xff) ? FTRUE : FFALSE
        end
        if _wifsignaled(st)
            return _unify_status(ld, Status, :signaled, st & 0x7f) ? FTRUE : FFALSE
        end
        if _wifstopped(st)
            return _unify_status(ld, Status, :stopped, (st >> 8) & 0xff) ? FTRUE : FFALSE
        end
        @assert false
    end

    return FFALSE
end

# ORIGINAL (S13CUNIX): upstream's `PL_unify_term(Status, CompoundArg(Name, 1), IntArg(N))`.
"Unify `t` with `name(n)`."
function _unify_status(
    ld::PL_local_data{T}, t::term_t, name::Symbol, n::Int
)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, name), 1) || return false
    a = PL_new_term_ref(ld)
    return PL_get_arg(ld, 1, t, a) && PL_unify_integer(ld, a, n)
end

# PORT: unix.c pl_kill as pl_kill2_va
# (PL_register_foreign("kill", 2, pl_kill, 0))
# DIVERGES: (2) varargs.
"`kill(+Pid, +Signal)`: send `Signal` to the process `Pid` (unix.c)."
function pl_kill2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Pid, Sig = PL__t0, PL__t0 + 1

    pid = PL_get_integer(ld, Pid)
    if pid === nothing || !(typemin(Cint) <= pid <= typemax(Cint))
        return if pl_error(ld, CLIB_ERR_ARGTYPE, 1, Pid, "pid"; pred="kill", arity=2)
            FTRUE
        else
            FFALSE
        end
    end
    sig = PL_get_signum_ex(ld, Sig)
    sig === nothing && return FFALSE

    # if ( kill(pid, sig) < 0 )
    if ccall((:kill, LIBC), Cint, (Cint, Cint), pid, sig) < 0
        return if pl_error(
            ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "kill", "process", Pid;
            pred="kill", arity=2
        )
            FTRUE
        else
            FFALSE
        end
    end
    # DIVERGES: a signal to the own process has arrived when upstream's kill() returns: here the event loop brings it.
    pid == Libc.getpid() && os_signals_turn!(ld, true)

    return FTRUE
end

# ── stream stuff ──────────────────────────────────────────────────────────────────────────────────

# PORT: unix.c pl_pipe as pl_pipe2_va
# (PL_register_foreign("pipe", 2, pl_pipe, 0))
# DIVERGES: (2) varargs; a failed `Sfdopen` answers false (upstream hands the NULL stream on);
# `PL_open_stream` is `PL_unify_stream` (SWI-Prolog.h).
"`pipe(-Read, -Write)`: a new pipe as two streams (unix.c)."
function pl_pipe2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Read, Write = PL__t0, PL__t0 + 1
    fd = zeros(Cint, 2)

    # if ( pipe(fd) != 0 )
    if ccall((:pipe, LIBC), Cint, (Ptr{Cint},), fd) != 0
        return if pl_error(
            ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "create", "pipe", 0;
            pred="pipe", arity=2
        )
            FTRUE
        else
            FFALSE
        end
    end

    in_, _ = Sfdopen(Int(fd[1]), "r")
    out, _ = Sfdopen(Int(fd[2]), "w")
    (in_ === nothing || out === nothing) && return FFALSE
    initStreamLocale(ld, in_)                       # pl-stream.c Snew, which Sfdopen calls
    initStreamLocale(ld, out)

    if PL_unify_stream(ld, Read, in_) && PL_unify_stream(ld, Write, out)
        return FTRUE
    end

    return FFALSE
end

# PORT: unix.c get_stream_no
# DIVERGES: the two out-arguments are the result, `(stream or nothing, descriptor)`; false is `nothing`.
"The descriptor number that `t` gives: an integer, or a stream (held until released) (unix.c)."
function get_stream_no(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{Union{Nothing, IOSTREAM}, Int}} where {T}
    fn = PL_get_integer(ld, t)
    fn !== nothing && typemin(Cint) <= fn <= typemax(Cint) && return (nothing, fn)
    s = PL_get_stream_handle(ld, t)
    s !== nothing && return (s, Sfileno(s))
    return nothing
end

# PORT: unix.c pl_dup as pl_dup2_va
# (PL_register_foreign("dup", 2, pl_dup, 0))
# DIVERGES: (2) varargs; the `goto out` is the order of the branches.
"`dup(+From, +To)`: make the descriptor of `To` a copy of that of `From` (unix.c)."
function pl_dup2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    from, to = PL__t0, PL__t0 + 1
    f::Union{Nothing, IOSTREAM} = nothing
    t::Union{Nothing, IOSTREAM} = nothing
    rval = FFALSE

    rf = get_stream_no(ld, from)
    if rf !== nothing
        f, fn = rf
        rt = get_stream_no(ld, to)
        if rt !== nothing
            t, tn = rt
            # if ( dup2(fn, tn) < 0 )
            if ccall((:dup2, LIBC), Cint, (Cint, Cint), fn, tn) < 0
                pl_error(
                    ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "dup", "stream", from;
                    pred="dup", arity=2
                )
            else
                rval = FTRUE
            end
        end
    end

    f === nothing || PL_release_stream(ld, f)
    t === nothing || PL_release_stream(ld, t)

    return rval
end

# PORT: unix.c pl_environ as pl_environ1_va
# (PL_register_foreign("environ", 1, pl_environ, 0))
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: (2) varargs.
"`environ(-List)`: the process environment as `Name=Value` pairs (unix.c)."
function pl_environ1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l = PL__t0
    t = PL_copy_term_ref(ld, l)
    t2 = PL_new_term_ref(ld)
    nt = PL_new_term_ref(ld)
    vt = PL_new_term_ref(ld)
    functor_equal2 = _err_functor(ld, Symbol("="), 2)

    env = @static if Sys.isapple()                              # HAVE__NSGETENVIRON
        unsafe_load(ccall(:_NSGetEnviron, Ptr{Ptr{Ptr{UInt8}}}, ()))
    else
        unsafe_load(cglobal((:environ, LIBC), Ptr{Ptr{UInt8}}))  # extern char **environ;
    end
    k = 1
    while true
        e = unsafe_load(env, k)                                 # for(e = environ; *e; e++)
        e == C_NULL && break
        k += 1
        entry = Vector{UInt8}(codeunits(unsafe_string(e)))
        s = findfirst(==(UInt8('=')), entry)                    # strchr(*e, '=')
        len = s === nothing ? length(entry) : s - 1
        # no "=": empty value
        if !PL_put_atom_nchars(ld, nt, len, entry) ||
            !PL_put_atom_chars(ld, vt, entry[(len + 2):end]) ||
            !PL_cons_functor(ld, nt, functor_equal2, nt, vt) ||
            !PL_unify_list(ld, t, t2, t) ||
            !PL_unify(ld, t2, nt)
            return FFALSE
        end
    end

    return PL_unify_nil(ld, t) ? FTRUE : FFALSE
end

# ── daemon IO ─────────────────────────────────────────────────────────────────────────────────────

# PORT: unix.c log_stream
# Write log output here (unix.c): one per process, as upstream's static.
const log_stream = Ref{Union{Nothing, IOSTREAM}}(nothing)

# PORT: unix.c dummy as unix_dummy
# (upstream's `IOFUNCTIONS dummy` is a filter record of `Sfilterfunctions`)
"The functions of a detached standard stream (unix.c `dummy`)."
struct unix_dummy <: AbstractSfilter end

# PORT: unix.c read_eof as Sfilter_read
"A detached stream reads end of file (unix.c)."
Sfilter_read(::unix_dummy, ::Vector{UInt8}, ::Int, ::Int)::Int = 0

# PORT: unix.c write_null as Sfilter_write
"A detached stream writes to the log stream, when there is one (unix.c)."
function Sfilter_write(::unix_dummy, mem::Vector{UInt8}, from::Int, count::Int)::Int
    s = log_stream[]
    if s !== nothing
        Slock(s)
        Sfwrite(mem, from, count, 1, s)
        Sunlock(s)
    end
    return count
end

# ORIGINAL (S13PKGNB): the `seek` member of `dummy`, which holds `seek_error` (see below).
"A detached stream has `seek` (unix.c `dummy`)."
Sfilter_seek_slots(::unix_dummy)::Int = SSLOT_SEEK

# PORT: unix.c seek_error as Sfilter_seek64
# (it leaves `errno` as it finds it)
"A detached stream cannot seek: -1 (unix.c)."
function Sfilter_seek64(::unix_dummy, ::Int64, ::Int)::Tuple{Int64, Int}
    return (Int64(-1), Int(Libc.errno()))
end

# PORT: unix.c close_null as Sfilter_close
"Closing a detached stream does nothing (unix.c)."
Sfilter_close(::unix_dummy)::Int = 0

# PORT: unix.c close_underlying_fd
"Close the terminal under `s` and leave `s` writing to the log stream (unix.c)."
function close_underlying_fd(s::Union{Nothing, IOSTREAM})::Nothing
    if s !== nothing
        fd = Sfileno(s)
        if fd >= 0 && (s.flags & SIO_ISATTY) != 0
            # SYNC: 10.1.21 (packages-clib 5ff56f1): open("/dev/null", O_RDWR)
            nfd = ccall((:open, LIBC), Cint, (Cstring, Cint), "/dev/null", 2)

            if nfd >= 0 && nfd != fd                            # keep fd in use: avoid reuse
                ccall((:dup2, LIBC), Cint, (Cint, Cint), nfd, fd)
                ccall((:close, LIBC), Cint, (Cint,), nfd)
            elseif nfd < 0
                ccall((:close, LIBC), Cint, (Cint,), fd)
            end

            s.functions = Sfilterfunctions
            s.filter = Ref{AbstractSfilter}(unix_dummy())
            s.flags &= ~(SIO_FILE | SIO_ISATTY)                # no longer a file
            s.flags |= SIO_LBUF                                 # do line-buffering
            s.fileno = -1
        end
    end
    return nothing
end

# PORT: unix.c detach_process
# DIVERGES: (1): the HAVE_SETSID branch.
"Detach from the controlling terminal (unix.c)."
function detach_process()::Nothing
    ccall((:setsid, LIBC), Cint, ())                            # setsid();
    return nothing
end

# PORT: unix.c pl_detach_IO as pl_detach_IO1_va
# (PL_register_foreign("detach_IO", 1, pl_detach_IO, 0))
# DIVERGES: (2) varargs.
"`detach_IO(+Stream)`: send the output of the standard streams to `Stream` and leave the terminal (unix.c)."
function pl_detach_IO1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = PL__t0

    if log_stream[] === nothing
        s = PL_get_stream_handle(ld, stream)
        s === nothing && return FFALSE
        symbol = PL_get_atom(ld, stream)
        symbol === nothing || PL_register_atom(ld, symbol)     # avoid AGC to close the stream
        log_stream[] = s
        PL_release_stream(ld, s)

        close_underlying_fd(Serror(ld))
        close_underlying_fd(Soutput(ld))
        close_underlying_fd(Sinput(ld))

        detach_process()
    end

    return FTRUE
end

# ── prctl ─────────────────────────────────────────────────────────────────────────────────────────

# ORIGINAL (S13CUNIX): <sys/prctl.h> `PR_GET_DUMPABLE`.
"`PR_GET_DUMPABLE` of <sys/prctl.h>."
const PR_GET_DUMPABLE = Cint(3)
# ORIGINAL (S13CUNIX): <sys/prctl.h> `PR_SET_DUMPABLE`.
"`PR_SET_DUMPABLE` of <sys/prctl.h>."
const PR_SET_DUMPABLE = Cint(4)

# PORT: unix.c pl_prctl as pl_prctl1_va
# (PL_register_foreign("prctl", 1, pl_prctl, 0))
# DIVERGES: (2) varargs; `prctl(2)` is variadic in C and `ccall`ed as such.
"`prctl(+Option)`: `set_dumpable(Bool)` or `get_dumpable(-Bool)` (unix.c)."
function pl_prctl1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    option = PL__t0
    na = PL_get_name_arity(ld, option)

    if na === nothing
        return PL_type_error(ld, "compound", option) ? FTRUE : FFALSE
    end

    name, arity = na
    opt = _atom_name(name)
    a = PL_new_term_refs(ld, 4)

    if arity <= 4
        for i in 1:arity
            PL_get_arg(ld, i, option, a + i - 1)
        end

        if opt == "set_dumpable" && arity == 1
            i = PL_get_bool_ex(ld, a)
            i === nothing && return FFALSE
            # if ( prctl(PR_SET_DUMPABLE, i, 0, 0, 0) >= 0 )
            rc = ccall(
                (:prctl, LIBC), Cint, (Cint, Culong...), PR_SET_DUMPABLE, Culong(i), 0, 0, 0
            )
            rc >= 0 && return FTRUE
            return if pl_error(
                ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "set_dumpable", "process", a;
                pred="prctl", arity=1
            )
                FTRUE
            else
                FFALSE
            end
        elseif opt == "get_dumpable" && arity == 1
            # int rc = prctl(PR_GET_DUMPABLE, 0,0,0,0);
            rc = ccall(
                (:prctl, LIBC), Cint, (Cint, Culong...), PR_GET_DUMPABLE, 0, 0, 0, 0
            )
            rc >= 0 && return PL_unify_bool(ld, a, rc != 0) ? FTRUE : FFALSE
            return if pl_error(
                ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "get_dumpable", "process", a;
                pred="prctl", arity=1
            )
                FTRUE
            else
                FFALSE
            end
        end
    end

    return PL_domain_error(ld, "prctl_option", option) ? FTRUE : FFALSE
end

# ── sysconf ───────────────────────────────────────────────────────────────────────────────────────

# No upstream twin: the rows of `confs` for each system. The `_SC_*` values are those of glibc (bits/confname.h), or of macOS's
# <unistd.h>, each read there at the line named; macOS has no `_SC_AVPHYS_PAGES`.
"The names `sysconf/1` answers and their `_SC_*` codes on macOS (`apple`) or Linux (unix.c)."
_confs(apple::Bool) =
    if apple
        (
            (1, "arg_max"),                                             # Libc include/unistd.h:229
            (2, "child_max"),                                           # :230
            (3, "clk_tck"),                                             # :231
            (5, "open_max"),                                            # :233
            (29, "pagesize"),                                           # :259
            (200, "phys_pages"),                                        # :383
            (57, "nprocessors_conf"),                                   # :286
            (58, "nprocessors_onln")                                    # :287
        )
    else
        (
            (0, "arg_max"),
            (1, "child_max"),
            (2, "clk_tck"),
            (4, "open_max"),
            (30, "pagesize"),
            (85, "phys_pages"),
            (86, "avphys_pages"),
            (83, "nprocessors_conf"),
            (84, "nprocessors_onln")
        )
    end
# PORT: unix.c confs
# DIVERGES: (5) the numbers are written out, see `_confs`; a tuple needs no closing `{0, NULL}`.
const confs = _confs(Sys.isapple())

# PORT: unix.c pl_sysconf as pl_sysconf1_va
# (PL_register_foreign("sysconf", 1, pl_sysconf, 0))
# DIVERGES: (2) varargs.
"`sysconf(?Conf)`: unify the argument of `Conf` with the value of the system configuration it names (unix.c)."
function pl_sysconf1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    conf = PL__t0
    na = PL_get_name_arity(ld, conf)

    if na !== nothing
        s = _atom_name(na[1])
        for (code, name) in confs
            if name == s
                a = PL_new_term_ref(ld)
                if PL_get_arg(ld, 1, conf, a)
                    # PL_unify_integer(a, sysconf(c->code))
                    v = ccall((:sysconf, LIBC), Clong, (Cint,), code)
                    return PL_unify_integer(ld, a, Int(v)) ? FTRUE : FFALSE
                end
                return FFALSE
            end
        end
        return FFALSE
    end

    return PL_type_error(ld, "compound", conf) ? FTRUE : FFALSE
end

# ── registration ──────────────────────────────────────────────────────────────────────────────────

# PORT: unix.c install_unix as clib_unix_extension
# (the registration table, in upstream's order)
# DIVERGES: (2) varargs; (3) a table of the static-extension route: its entries sit in `_FOREIGN_VA` after those
# of files.c (src/pl-ext.jl), not in `_PRED_TABLES`, so `initBuildIns!` does not register them.
"unix.c's registration table (`install_unix`'s `PL_register_foreign` calls)."
const clib_unix_extension = (
    PL_extension("fork_", 1, pl_fork_1_va, PL_FA_VARARGS),
    PL_extension("exec", 1, pl_exec1_va, PL_FA_VARARGS),
    PL_extension("wait", 2, pl_wait2_va, PL_FA_VARARGS),
    PL_extension("kill", 2, pl_kill2_va, PL_FA_VARARGS),
    PL_extension("pipe", 2, pl_pipe2_va, PL_FA_VARARGS),
    PL_extension("dup", 2, pl_dup2_va, PL_FA_VARARGS),
    PL_extension("detach_IO", 1, pl_detach_IO1_va, PL_FA_VARARGS),
    PL_extension("environ", 1, pl_environ1_va, PL_FA_VARARGS),
    PL_extension("prctl", 1, pl_prctl1_va, PL_FA_VARARGS),
    PL_extension("sysconf", 1, pl_sysconf1_va, PL_FA_VARARGS)
)

# PORT: unix.c install_unix
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_UNIX_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicates of library(unix) in the module `m` (unix.c `install_unix`)."
function install_unix(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_unix_extension)
        Sys.isapple() && e.predicate_name == "prctl" && continue        # #ifdef HAVE_PRCTL
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_UNIX_FIRST + k, e.flags)
    end
    return nothing
end
