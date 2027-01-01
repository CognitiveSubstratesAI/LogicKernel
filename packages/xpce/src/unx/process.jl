# UPSTREAM: swipl-devel packages/xpce/src/unx/process.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class process. Unix: HAVE_FORK, HAVE_PTYS, HAVE_KILL, USE_SIGCHLD and USE_GRANTPT, so getPseudoTTY() and getSlave() (the
# search for a BSD pty) are not compiled. Windows: openProcess is msw/msprocess.jl's, ws_kill_process sdl/sdlstream.jl's.
#
# DIVERGES, two places, both because a Julia process has several threads and its own SIGCHLD handling:
# (1) a child is started by posix_spawn(), not by fork() and exec(). What C's child does before exec() is a file action of the
#     spawn (chdir, setsid, the three descriptors, closing the others) or is done by the parent on the slave (grantpt, copyTty).
#     Where C's child prints a message and exits with CHILD_NOPTY or CHILD_NOEXEC, a shell does just that in its place, so
#     ->exited sees the same status. When the slave cannot be
#     opened or no child can be made at all, ->open fails.
# (2) SIGCHLD is watched by libuv (uv_signal_start), not by sigaction(): on a loop of its own, run by a thread of its own, which calls
#     child_changed(). Julia's own loop is not run while the main thread waits in the window system, so the child's end would not
#     wake that wait, as C's handler does through child_pipe.

# PORT: process.c OsError as OsError_process
OsError_process()::Name = getOsErrorPce(GD.PCE)

"The changing statics of process.c."
mutable struct process_state
    ProcessChain::Union{Nothing, Chain}     # running process objects
    initialised::Int                        # signals initialised
    const child_pipe::Vector{Cint}
    process_state() = new(nothing, 0, Cint[-1, -1])
end
const S_process = process_state()

# PORT: process.c signames
"The names of the signals from number 0 on: `signames[n + 1]`."
const signames = Name[
    NAME_null,                      # 0 is not defined
    NAME_hup,                       # 1
    NAME_int,                       # 2
    NAME_quit,                      # 3
    NAME_ill,                       # 4
    NAME_trap,                      # 5
    NAME_abrt,                      # 6
    NAME_emt,                       # 7
    NAME_fpe,                       # 8
    NAME_kill,                      # 9
    NAME_bus,                       # 10
    NAME_segv,                      # 11
    NAME_sys,                       # 12
    NAME_pipe,                      # 13
    NAME_alrm,                      # 14
    NAME_term,                      # 15
    NAME_urg,                       # 16
    NAME_stop,                      # 17
    NAME_tstp,                      # 18
    NAME_cont,                      # 19
    NAME_chld,                      # 20
    NAME_ttin,                      # 21
    NAME_ttou,                      # 22
    NAME_io,                        # 23
    NAME_xcpu,                      # 24
    NAME_xfsz,                      # 25
    NAME_vtalrm,                    # 26
    NAME_prof,                      # 27
    NAME_winch,                     # 28
    NAME_lost,                      # 29
    NAME_usr1,                      # 30
    NAME_usr2                       # 31
]

# ORIGINAL: `signames[n]`, NULL above the last one.
signame_process(n::Int)::PceAny =
    0 <= n < length(signames) ? instance(signames[n + 1]) : nothing

@static if !Sys.iswindows()

    # ORIGINAL: <sys/wait.h>, <poll.h> and <fcntl.h>, the same on Linux and macOS.
    const WNOHANG = 1
    const WUNTRACED = 2
    WIFEXITED(st::Int)::Bool = (st & 0x7f) == 0
    WEXITSTATUS(st::Int)::Int = (st >> 8) & 0xff
    WIFSTOPPED(st::Int)::Bool = (st & 0xff) == 0x7f
    WSTOPSIG(st::Int)::Int = (st >> 8) & 0xff
    WIFSIGNALED(st::Int)::Bool = (st & 0x7f) != 0 && (st & 0x7f) != 0x7f
    WTERMSIG(st::Int)::Int = st & 0x7f

    struct pollfd
        fd::Cint
        events::Cshort
        revents::Cshort
    end
    const POLLIN = Cshort(0x01)
    const POLLERR = Cshort(0x08)
    const POLLHUP = Cshort(0x10)
    const O_NONBLOCK = Cint(Base.Filesystem.JL_O_NONBLOCK)
    const O_NOCTTY = Int(Base.Filesystem.JL_O_NOCTTY)

    # PORT: process.c child_changed
    """
    SIGCHLD may arrive at any moment, so the handler only writes a byte to child_pipe. Its read end is watched by the window
    system, which calls reapChildProcesses() from the main thread's event loop.
    """
    function child_changed(handle::Ptr{Cvoid}, sig::Cint)::Cvoid
        saved_errno = Libc.errno()

        if S_process.child_pipe[2] >= 0
            write_unx(Int(S_process.child_pipe[2]), UInt8['c'], 1, 1)
            # pipe full: a wakeup is pending
        end

        Libc.errno(saved_errno)
        return nothing
    end

    "The thread of DIVERGES (2): runs the loop that watches SIGCHLD. It waits `gc_safe`, so no collection waits for it."
    function child_watch_thread(loop::Ptr{Cvoid})::Ptr{Cvoid}
        @ccall gc_safe = true uv_run(loop::Ptr{Cvoid}, 0::Cint)::Cint       # UV_RUN_DEFAULT
        return C_NULL
    end

    function start_child_watch_thread(loop::Ptr{Cvoid})::Nothing
        thread = Ref{Csize_t}(0)
        fn = @cfunction(child_watch_thread, Ptr{Cvoid}, (Ptr{Cvoid},))
        rc = @ccall pthread_create(
            thread::Ptr{Csize_t}, C_NULL::Ptr{Cvoid}, fn::Ptr{Cvoid}, loop::Ptr{Cvoid}
        )::Cint
        rc == 0 || Cprintf("Cannot create the thread for SIGCHLD: %s\n", Libc.strerror(rc))
        return nothing
    end

    # PORT: process.c make_child_pipe
    function make_child_pipe()::Bool
        child_pipe = S_process.child_pipe
        (@ccall pipe(child_pipe::Ptr{Cint})::Cint) != 0 && return false

        for fd in child_pipe
            @ccall fcntl(fd::Cint, 2::Cint; 1::Cint)::Cint          # F_SETFD, FD_CLOEXEC
            fl = @ccall fcntl(fd::Cint, 3::Cint)::Cint              # F_GETFL
            @ccall fcntl(fd::Cint, 4::Cint; (fl | O_NONBLOCK)::Cint)::Cint  # F_SETFL
        end

        return true
    end

    # PORT: process.c drain_input_process
    """
    A child terminated. Everything it wrote is in the pipe, so handle that input before reporting the termination: the
    terminate message may rely on having seen all output. We only read what is available, as the output may be held open by a
    process the child started. At the end of the output handleInputStream() closes the input.
    """
    @pce function drain_input_process(p::Process)::Nothing
        for i in 1:1000
            p.rdfd >= 0 && !onFlag(p, F_FREED | F_FREEING) || break
            pfd = Ref(pollfd(p.rdfd, POLLIN, 0))

            n = @ccall poll(pfd::Ptr{pollfd}, 1::Culong, 0::Cint)::Cint
            if n <= 0 || (pfd[].revents & (POLLIN | POLLHUP | POLLERR)) == 0
                break
            end
            handleInputStream(p)
        end
    end

    # PORT: process.c reapChildProcesses
    """
    Called from the main thread after child_changed() wrote to `fd`, the read end of child_pipe. Empty the pipe before reaping,
    such that a child that changes later wakes us again.
    """
    @pce function reapChildProcesses(fd::Int)::Nothing
        buf = Vector{UInt8}(undef, 64)

        while read_unx(fd, buf, 64) > 0
        end

        @DEBUG NAME_process Cprintf("reapChildProcesses()\n")

        @for_chain S_process.ProcessChain o begin
            p = Process(o)
            pid = valInt(p.pid)
            wstatus = Ref{Cint}(0)
            rstat::PceAny = NIL
            sel::PceAny = NIL

            rc = @ccall waitpid(
                pid::Cint, wstatus::Ptr{Cint}, (WNOHANG | WUNTRACED)::Cint
            )::Cint
            if rc == pid
                st = Int(wstatus[])
                if WIFSTOPPED(st)
                    sel = NAME_stopped
                    rstat = signame_process(WSTOPSIG(st))
                elseif WIFSIGNALED(st)
                    sel = NAME_killed
                    rstat = signame_process(WTERMSIG(st))
                elseif WIFEXITED(st)
                    sel = NAME_exited
                    rstat = toInt(WEXITSTATUS(st))
                end

                if notNil(rstat)
                    @DEBUG NAME_process Cprintf(
                        "Posting %s->%s: %s\n", pp(p), pp(sel), pp(rstat)
                    )
                    sel != NAME_stopped && drain_input_process(p)
                    sendPCE(p, sel, rstat)
                end
            end
        end
    end

end # !Sys.iswindows()

# PORT: process.c killAllProcesses
@pce function killAllProcesses(status_::Int)::Nothing
    @for_cell c S_process.ProcessChain begin
        p = Process(c.value)

        errorPce(p, NAME_killedOnExit)
        killProcess(p, NAME_hup)
        killProcess(p, NAME_kill)
    end
end

# PORT: process.c setupProcesses
function setupProcesses()::Nothing
    if S_process.initialised == 0
        @static if !Sys.iswindows()
            if make_child_pipe()
                ws_watch_child_processes(Int(S_process.child_pipe[1]))

                # DIVERGES (2): in place of sigaction(); the loop, its handle and its thread live as long as the process
                SIGCHLD = Sys.islinux() ? 17 : 20
                UV_SIGNAL = 16
                loop = Libc.malloc(Int(@ccall uv_loop_size()::Csize_t))
                @ccall uv_loop_init(loop::Ptr{Cvoid})::Cint
                handle = Libc.malloc(Int(@ccall uv_handle_size(UV_SIGNAL::Cint)::Csize_t))
                @ccall uv_signal_init(loop::Ptr{Cvoid}, handle::Ptr{Cvoid})::Cint
                cb = @cfunction(child_changed, Cvoid, (Ptr{Cvoid}, Cint))
                @ccall uv_signal_start(
                    handle::Ptr{Cvoid}, cb::Ptr{Cvoid}, SIGCHLD::Cint
                )::Cint
                start_child_watch_thread(loop)
            else
                Cprintf("Cannot create pipe for SIGCHLD: %s\n", Libc.strerror(Libc.errno()))
            end
        end
        at_pce_exit(killAllProcesses, ATEXIT_FIFO)
        S_process.initialised += 1
    end
    return nothing
end

# PORT: process.c initialiseProcess
@pce function initialiseProcess(
    p::Process, cmd::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    initialiseStream(p, NIL, NIL, NIL, DEFAULT)

    @assign p name cmd
    @assign p arguments newObjectv(GD.ClassVector, argc, argv)
    @assign p status NAME_inactive
    @assign p use_tty (Sys.iswindows() ? OFF : ON)      # HAVE_PTYS
    @assign p directory DEFAULT

    return SUCCEED
end

# PORT: process.c unlinkProcess
@pce function unlinkProcess(p::Process)::status
    closeInputProcess(p)                        # close input
    deleteChain(S_process.ProcessChain, p)
    notNil(p.pid) && killProcess(p, NAME_hup)
    notNil(p.pid) && killProcess(p, NAME_kill)  # doesn't listen ...
    ws_done_process(p)                          # stop watching it (SYNC 11.0.4: a193944c8)

    return SUCCEED
end

# PORT: process.c pidProcess
"Used by msw/msprocess.c too."
@pce function pidProcess(p::Process, pid::PceInt)::status
    setupProcesses()

    @assign p pid pid
    appendChain(S_process.ProcessChain, p)

    return SUCCEED
end

# PORT: process.c doneProcess
@pce function doneProcess(p::Process)::status
    ws_done_process(p)

    deleteChain(S_process.ProcessChain, p)
    @assign p pid NIL

    return SUCCEED
end

# PORT: process.c closeInputProcess
@pce function closeInputProcess(p::Process)::status
    closeInputStream(p)
    closeOutputStream(p)

    @assign p tty NIL

    return SUCCEED
end

# ── environment handling ────────────────────────────────────────────────────────────────────────────────

# ORIGINAL: C's `environ`.
@static if Sys.isapple()
    environ_process()::Ptr{Ptr{UInt8}} =
        unsafe_load(@ccall _NSGetEnviron()::Ptr{Ptr{Ptr{UInt8}}})
elseif Sys.iswindows()
    environ_process()::Ptr{Ptr{UInt8}} = unsafe_load(cglobal(:_environ, Ptr{Ptr{UInt8}}))
else
    environ_process()::Ptr{Ptr{UInt8}} = unsafe_load(cglobal(:environ, Ptr{Ptr{UInt8}}))
end

@static if !Sys.iswindows()
    # PORT: process.c initEnvironment
    "The environment of the child, `nothing` for our own. (C: the child sets `environ`; DIVERGES (1).)"
    @pce function initEnvironment(p::Process)::Union{Nothing, Vector{String}}
        isNil(p.environment) && return nothing
        env = String[]

        @for_cell c p.environment.attributes begin
            a = Attribute(c.value)
            ns = CharArray(a.name).data
            vs = CharArray(a.value).data

            if isstrA(ns) && isstrA(vs)
                e = UInt8[str_fetchA(ns, i) for i in 0:(ns.s_size - 1)]
                push!(e, UInt8('='))
                append!(e, UInt8[str_fetchA(vs, i) for i in 0:(vs.s_size - 1)])

                push!(env, String(e))
            else
                Cprintf("Ignored wide string in environment\n")
            end
        end

        return env
    end
end

# PORT: process.c getEnvironmentProcess
@pce function getEnvironmentProcess(p::Process)::Union{Nothing, Sheet}
    if isNil(p.environment)
        env = environ_process()

        @assign p environment newObject(GD.ClassSheet)
        while (ptr = unsafe_load(env)) != C_NULL
            e = unsafe_string(ptr)

            @DEBUG NAME_environment Cprintf("env = %s\n", e)
            q = findfirst('=', e)
            if q !== nothing
                ns = PceString()
                vs = PceString()
                name = String(codeunits(e)[1:(q - 1)])
                value = String(codeunits(e)[(q + 1):end])

                str_set_n_ascii(ns, sizeof(name), name)
                str_set_n_ascii(vs, sizeof(value), value)
                valueSheet(p.environment, StringToName(ns), StringToName(vs))
            else
                valueSheet(p.environment, CtoName(e), NAME_)
            end
            env += sizeof(Ptr{UInt8})
        end
    end

    return p.environment
end

# PORT: process.c environmentProcess
@pce function environmentProcess(p::Process, name::Name, value::CharArray)::status
    return valueSheet(getEnvironmentProcess(p), name, value)
end

# ── open ────────────────────────────────────────────────────────────────────────────────────────────────

# PORT: process.c CHILD_BASE
const CHILD_BASE = 128
# PORT: process.c CHILD_NOPTY
const CHILD_NOPTY = CHILD_BASE + 1
# PORT: process.c CHILD_NOEXEC
const CHILD_NOEXEC = CHILD_BASE + 2

@static if !Sys.iswindows()

    # ORIGINAL: the three descriptors of a child: a pty to open as its terminal, or the ends of two pipes.
    struct child_stdio
        line::Union{Nothing, String}
        rd::Int
        wr::Int
    end

    # ORIGINAL: the `char **` of `v`, valid while `v` is preserved (a Julia String ends in a 0).
    function cstrings_process(v::Vector{String})::Vector{Ptr{UInt8}}
        ptrs = Ptr{UInt8}[pointer(s) for s in v]
        return push!(ptrs, C_NULL)
    end

    # ORIGINAL: DIVERGES (1), one posix_spawn(): the pid and 0, or -1 and the errno. The signal mask of the child is empty: Julia
    # blocks signals in its threads, a C program does not.
    function spawn_process(
        exe::String, argv::Vector{String}, env::Union{Nothing, Vector{String}},
        dir::Union{Nothing, String}, stdio::child_stdio
    )::Tuple{Int, Int}
        fa = zeros(UInt64, 128)                 # posix_spawn_file_actions_t
        attr = zeros(UInt64, 128)               # posix_spawnattr_t
        mask = zeros(UInt64, 16)                # sigset_t
        @ccall posix_spawn_file_actions_init(fa::Ptr{UInt64})::Cint
        @ccall posix_spawnattr_init(attr::Ptr{UInt64})::Cint
        flags = 8                               # POSIX_SPAWN_SETSIGMASK
        @ccall posix_spawnattr_setsigmask(attr::Ptr{UInt64}, mask::Ptr{UInt64})::Cint
        if dir !== nothing
            @ccall posix_spawn_file_actions_addchdir_np(fa::Ptr{UInt64}, dir::Cstring)::Cint
        end
        if stdio.line !== nothing
            flags |= Sys.isapple() ? 1024 : 128     # POSIX_SPAWN_SETSID
            @ccall posix_spawn_file_actions_addopen(
                fa::Ptr{UInt64}, 0::Cint, stdio.line::Cstring, O_RDWR::Cint, 0::Base.Cmode_t
            )::Cint
            @ccall posix_spawn_file_actions_adddup2(fa::Ptr{UInt64}, 0::Cint, 1::Cint)::Cint
            @ccall posix_spawn_file_actions_adddup2(fa::Ptr{UInt64}, 0::Cint, 2::Cint)::Cint
        else
            @ccall posix_spawn_file_actions_adddup2(
                fa::Ptr{UInt64}, stdio.rd::Cint, 0::Cint
            )::Cint
            @ccall posix_spawn_file_actions_adddup2(
                fa::Ptr{UInt64}, stdio.wr::Cint, 1::Cint
            )::Cint
            @ccall posix_spawn_file_actions_adddup2(
                fa::Ptr{UInt64}, stdio.wr::Cint, 2::Cint
            )::Cint
        end
        for name in readdir("/dev/fd"; sort=false)      # close remaining open fd's
            fd = tryparse(Int, name)
            fd === nothing && continue
            if fd > 2 && (@ccall fcntl(fd::Cint, 1::Cint)::Cint) != -1      # F_GETFD
                @ccall posix_spawn_file_actions_addclose(fa::Ptr{UInt64}, fd::Cint)::Cint
            end
        end
        @ccall posix_spawnattr_setflags(attr::Ptr{UInt64}, flags::Cshort)::Cint

        pid = Ref{Cint}(-1)
        rc = GC.@preserve argv env begin
            av = cstrings_process(argv)
            ev = env === nothing ? Ptr{UInt8}[] : cstrings_process(env)
            GC.@preserve ev begin
                envp = env === nothing ? environ_process() : pointer(ev)
                @ccall posix_spawn(
                    pid::Ptr{Cint}, exe::Cstring, fa::Ptr{UInt64}, attr::Ptr{UInt64},
                    av::Ptr{Ptr{UInt8}}, envp::Ptr{Ptr{UInt8}}
                )::Cint
            end
        end
        @ccall posix_spawn_file_actions_destroy(fa::Ptr{UInt64})::Cint
        @ccall posix_spawnattr_destroy(attr::Ptr{UInt64})::Cint

        return rc == 0 ? (Int(pid[]), 0) : (-1, Int(rc))
    end

    # ORIGINAL: execvp() by spawn_process(): the file is searched in the PATH of the child's environment, a file without a
    # known header is run by /bin/sh.
    function spawnp_process(
        argv::Vector{String}, env::Union{Nothing, Vector{String}},
        dir::Union{Nothing, String}, stdio::child_stdio
    )::Tuple{Int, Int}
        file = argv[1]
        isempty(file) && return (-1, Int(Libc.ENOENT))
        if '/' in file
            tries = [file]
        else
            path = "/bin:/usr/bin"
            if env === nothing
                path = get(ENV, "PATH", path)
            else
                i = findfirst(startswith("PATH="), env)
                i !== nothing && (path = String(codeunits(env[i])[6:end]))
            end
            tries = [isempty(d) ? file : "$d/$file" for d in split(path, ':')]
        end

        denied = false
        err = Int(Libc.ENOENT)
        for exe in tries
            pid, err = spawn_process(exe, argv, env, dir, stdio)
            pid >= 0 && return (pid, 0)
            if err == Libc.ENOEXEC
                return spawn_process(
                    "/bin/sh", ["/bin/sh"; exe; argv[2:end]], env, dir, stdio
                )
            elseif err == Libc.EACCES
                denied = true
            elseif err != Libc.ENOENT &&
                err != Libc.ENOTDIR &&
                err != Libc.ESTALE &&
                err != Libc.ENODEV &&
                err != Libc.ETIMEDOUT
                return (-1, err)
            end
        end
        return (-1, denied ? Int(Libc.EACCES) : err)
    end

    # ORIGINAL: the child that prints `message` and exits with `code`, as C's child does when it cannot go on.
    function spawn_exit_process(message::String, code::Int, stdio::child_stdio)::Int
        script = "printf '%s\\n' \"\$1\" >&2; exit \$2"
        argv = ["/bin/sh", "-c", script, "xpce", message, string(code)]
        pid, err = spawn_process("/bin/sh", argv, nothing, nothing, stdio)
        pid < 0 && Libc.errno(err)
        return pid
    end

    # ORIGINAL: the child of forkProcess() up to its exec(): the directory, the environment. The pid, or -1.
    @pce function start_child_process(
        p::Process, stdio::child_stdio, argv::Vector{String}
    )::Int
        dir = nothing
        if notDefault(p.directory)
            path = nameToFN(p.directory.path)
            if existsDirectory(p.directory) && access_unx(path, X_OK) == 0
                dir = path
            else                                # C: cdDirectory() fails in the child, which goes on
                errorPce(p.directory, NAME_chdir, p.directory.path, OsError_process())
            end
        end
        env = initEnvironment(p)

        pid, err = spawnp_process(argv, env, dir, stdio)
        pid >= 0 && return pid
        return spawn_exit_process(
            "[PCE: Failed to start $(argv[1]): $(Libc.strerror(err))]",
            CHILD_NOEXEC, stdio
        )
    end

    # PORT: process.c process_argv
    """
    The argument vector for execvp(): the program and its arguments in the encoding of file names, as process_create/3 uses.
    `nothing` if a text cannot be encoded.
    """
    # SYNC 11.0.4: 463ab338b
    @pce function process_argv(p::Process)::Union{Nothing, Vector{String}}
        argc = valInt(p.arguments.size)

        s = charArrayToFN(p.name)
        s === nothing && return nothing
        argv = String[s]
        for i in 1:argc
            s = charArrayToFN((p.arguments.elements::Vector{PceAny})[i])
            s === nothing && return nothing
            push!(argv, s)
        end

        return argv
    end

    # PORT: process.c forkProcess
    # SYNC 11.0.4: 84a23e8f5 (the handler of SIGCHLD), 463ab338b (a function of its own). 2b8fd86a0 (close_fds_from()) has nothing to
    # change here: spawn_process() closes the descriptors that are open, not every possible one, and never one below 3.
    @pce function forkProcess(p::Process, argv::Vector{String})::status
        setupProcesses()                        # SIGCHLD of a fast child is lost if the handler is installed after fork()

        if p.use_tty == ON
            master = open_unx("/dev/ptmx", O_RDWR, 0)
            if master < 0
                Cprintf(
                    "[PCE: Failed to get pseudo tty: %s]\n", strName(OsError_process())
                )
                return FAIL
            end

            @DEBUG NAME_process Cprintf("Ready to fork\n")

            # DIVERGES (1): C's child does this, up to its exec()
            slave = -1
            line = nothing
            if (@ccall grantpt(master::Cint)::Cint) >= 0 &&
                (@ccall unlockpt(master::Cint)::Cint) >= 0
                ptr = @ccall ptsname(master::Cint)::Ptr{UInt8}
                if ptr != C_NULL
                    line = unsafe_string(ptr)
                    slave = open_unx(line, O_RDWR | O_NOCTTY, 0)
                end
            end
            if slave < 0
                Cprintf(
                    "[PCE: failed to get slave pty: %s]\n", strName(OsError_process())
                )
                close_unx(master)
                return FAIL
            end
            stdio = child_stdio(line, -1, -1)

            @DEBUG NAME_process Cprintf("Slave %s at %d\n", line, slave)
            if copyTty(p, line, slave)
                @DEBUG NAME_process Cprintf("%s initialised\n", line)
                pid = start_child_process(p, stdio, argv)
            else
                pid = spawn_exit_process(
                    "[PCE: failed to reset $line: $(strName(OsError_process()))]",
                    CHILD_NOPTY, stdio
                )
            end
            err = Libc.errno()
            close_unx(slave)
            if pid < 0
                close_unx(master)
                Libc.errno(err)
                return errorPce(p, NAME_execError, OsError_process())
            end

            @assign p tty CtoName(line)
            pidProcess(p, toInt(pid))
            p.rdfd = p.wrfd = master
            p.rdstream = nothing
            @assign p status NAME_running
        else                                # no tty: use pipes
            wrfd = Cint[-1, -1]
            rdfd = Cint[-1, -1]

            if (@ccall pipe(wrfd::Ptr{Cint})::Cint) != 0
                return errorPce(p, NAME_noPipe, OsError_process())
            end
            if (@ccall pipe(rdfd::Ptr{Cint})::Cint) != 0
                close_unx(Int(wrfd[1]))
                close_unx(Int(wrfd[2]))
                return errorPce(p, NAME_noPipe, OsError_process())
            end

            pid = start_child_process(p, child_stdio(nothing, wrfd[1], rdfd[2]), argv)
            err = Libc.errno()
            close_unx(Int(wrfd[1]))
            close_unx(Int(rdfd[2]))
            if pid < 0
                close_unx(Int(wrfd[2]))
                close_unx(Int(rdfd[1]))
                Libc.errno(err)
                return errorPce(p, NAME_execError, OsError_process())
            end
            pidProcess(p, toInt(pid))
            p.wrfd = Int(wrfd[2])
            p.rdfd = Int(rdfd[1])
            @assign p status NAME_running
        end

        return SUCCEED
    end

    # PORT: process.c openProcess
    # SYNC 11.0.4: 463ab338b
    @pce function openProcess(
        p::Process, cmd::CharArray, argc::Int, argv::AbstractVector{PceAny}
    )::status
        if notDefault(cmd)
            notNil(p.pid) && return errorPce(p, NAME_noChangeAfterOpen)

            @assign p name cmd
            @assign p arguments newObjectv(GD.ClassVector, argc, argv)
        end

        if isNil(p.pid)
            exec_argv = process_argv(p)

            if exec_argv === nothing
                return errorPce(p, NAME_execError, CtoName("cannot encode the command"))
            end
            forkProcess(p, exec_argv) || return FAIL

            inputStream(p, DEFAULT)
        end

        return SUCCEED
    end

end # !Sys.iswindows()

# PORT: process.c killProcess
# SYNC 11.0.4: a193944c8
@pce function killProcess(p::Process, sig::PceAny)::status
    isDefault(sig) && (sig = NAME_term)

    if isInteger(sig)
        n = valInt(sig)
    else
        n = 1
        while n < length(signames)
            signames[n + 1] == sig && break
            n += 1
        end
        n == length(signames) && return errorPce(p, NAME_unknownSignal, sig)
    end

    if isNil(p.pid)
        n != 1 && n != 9 && n != 15 && errorPce(p, NAME_notOpen)
        return FAIL
    end

    @static if !Sys.iswindows()
        @ccall kill(valInt(p.pid)::Cint, n::Cint)::Cint
    else
        ws_kill_process(p, n)
        if p.status == NAME_running && (n == 1 || n == 9 || n == 15)
            @assign p code signames[n + 1]             # reported as ->killed
        end
    end

    return SUCCEED
end

# PORT: process.c stoppedProcess
@pce function stoppedProcess(p::Process, sig::Name)::status
    @DEBUG NAME_process Cprintf("Process %s: stopped on %s\n", pp(p.name), pp(sig))
    @assign p status NAME_stopped
    @assign p code sig

    return SUCCEED
end

# PORT: process.c killedProcess
@pce function killedProcess(p::Process, sig::Name)::status
    @DEBUG NAME_process Cprintf("Process %s: killed on %s\n", pp(p.name), pp(sig))
    @assign p status NAME_killed
    @assign p code sig
    addCodeReference(p)
    doneProcess(p)
    if notNil(p.terminate_message)
        forwardReceiverCodev(p.terminate_message, p, 1, PceAny[instance(sig)])
    end
    delCodeReference(p)

    return SUCCEED
end

# PORT: process.c exitedProcess
@pce function exitedProcess(p::Process, stat::PceInt)::status
    @DEBUG NAME_process Cprintf(
        "Process %s: exited with status %s\n", pp(p.name), pp(stat)
    )

    if p.status != NAME_exited
        addCodeReference(p)

        @assign p status NAME_exited
        @assign p code stat
        doneProcess(p)

        if stat == toInt(CHILD_NOPTY) && !Sys.iswindows()
            errorPce(p, NAME_ptyError)
            closeInputProcess(p)
        elseif stat == toInt(CHILD_NOEXEC) && !Sys.iswindows()
            closeInputProcess(p)
            errorPce(p, NAME_execError, CtoName(""))
        elseif stat != ZERO
            errorPce(p, NAME_processExitStatus, stat)
        end

        if notNil(p.terminate_message)
            forwardReceiverCodev(p.terminate_message, p, 1, PceAny[stat])
        end
        delCodeReference(p)
    end

    return SUCCEED
end

# PORT: process.c endOfFileProcess
# SYNC 11.0.4: a193944c8
"""
End of the output of the process. If we can see the process terminate (USE_SIGCHLD), reapChildProcesses() reports it with its
actual status. The process may continue after closing its output. On Windows, the watch on the process handle reports it, but leaves
that to us if the process terminated before the end of its output.
"""
@pce function endOfFileProcess(p::Process)::status
    @DEBUG NAME_stream Cprintf("Process %s: end of input\n", pp(p))

    @static if Sys.iswindows()
        ws_end_of_output_process(p)
    end

    return SUCCEED
end

# PORT: process.c waitProcess
"""
Wait for the end of the output (as stream->wait) and for the process to terminate, such that <-status and <-code are known.
"""
@pce function waitProcess(p::Process)::status
    while !onFlag(p, F_FREED | F_FREEING) && (p.rdfd >= 0 || p.status == NAME_running)
        dispatchDisplayManager(TheDisplayManager(), DEFAULT, DEFAULT)
    end

    return SUCCEED
end

# PORT: process.c useTtyProcess
@pce function useTtyProcess(p::Process, val::BoolObj)::status
    notNil(p.pid) && return errorPce(p, NAME_noChangeAfterOpen)

    @assign p use_tty val

    return SUCCEED
end

# PORT: process.c directoryProcess
@pce function directoryProcess(p::Process, dir::Directory)::status
    notNil(p.pid) && return errorPce(p, NAME_noChangeAfterOpen)

    @assign p directory dir
    return SUCCEED
end

# ── class declaration ───────────────────────────────────────────────────────────────────────────────────

# PORT: process.c T_open as T_open_process
const T_open_process = ["command=[char_array]", "argument=char_array ..."]
# PORT: process.c T_initialise as T_initialise_process
const T_initialise_process = ["command=char_array", "argument=char_array ..."]
# PORT: process.c T_environment as T_environment_process
const T_environment_process = ["name=name", "value=char_array"]

# PORT: process.c var_process
const var_process = vardecl[
    IV(NAME_name, "char_array", IV_GET, NAME_command, "Name of command executed"),
    IV(NAME_arguments, "vector", IV_GET, NAME_command, "Vector with arguments"),
    IV(NAME_status, "name", IV_GET, NAME_status, "Status of the associated process"),
    IV(NAME_code, "name|int*", IV_GET, NAME_status, "Signal name or exit status"),
    SV(
        NAME_useTty, "bool", IV_GET | IV_STORE, useTtyProcess,
        NAME_tty, "Use pseudo-tty (@on) or pipes (@off)"
    ),
    IV(NAME_tty, "name*", IV_GET, NAME_tty, "Pseudo-tty used for communication"),
    IV(
        NAME_terminateMessage, "code*", IV_BOTH,
        NAME_input, "Forwarded when the process terminates"
    ),
    IV(NAME_pid, "int*", IV_GET, NAME_status, "Process id of child process"),
    IV(
        NAME_directory, "[directory]", IV_GET,
        NAME_environment, "Directory to start the child"
    ),
    IV(
        NAME_environment, "sheet*", IV_NONE,
        NAME_environment, "Environment for the process"
    )
]

# PORT: process.c send_process
const send_process = senddecl[
    SM(
        NAME_initialise, 2, T_initialise_process, initialiseProcess,
        DEFAULT, "Create process from command and arguments"
    ),
    SM(NAME_unlink, 0, nothing, unlinkProcess, DEFAULT, "Cleanup process"),
    SM(
        NAME_kill, 1, "signal=[1..31|name]", killProcess,
        NAME_control, "Send signal to the [term] process"
    ),
    SM(
        NAME_open, 2, T_open_process, (@later openProcess),
        NAME_control, "Start the process [with new command]"
    ),
    SM(
        NAME_directory, 1, "[directory]", directoryProcess,
        NAME_environment, "Start process in this directory"
    ),
    SM(
        NAME_environment, 2, T_environment_process, environmentProcess,
        NAME_environment, "Set environment variable"
    ),
    SM(
        NAME_endOfFile, 0, nothing, endOfFileProcess,
        NAME_input, "Send when end-of-file is reached"
    ),
    SM(
        NAME_exited, 1, "status=int", exitedProcess,
        NAME_input, "Process has exited with status"
    ),
    SM(
        NAME_killed, 1, "signal=name", killedProcess,
        NAME_input, "Process has terminated on named signal"
    ),
    SM(
        NAME_stopped, 1, "signal=name", stoppedProcess,
        NAME_input, "Process has stopped on named signal"
    ),
    SM(
        NAME_close, 0, nothing, (@later closeOutputStream),
        NAME_output, "Same as ->close_output"
    ),
    SM(
        NAME_wait, 0, nothing, waitProcess,
        NAME_control, "Wait for the output to end and the process to terminate"
    )
]

# PORT: process.c get_process
const get_process = getdecl[
    GM(
    NAME_environment, 0, "sheet", nothing, getEnvironmentProcess,
    NAME_environment, "Sheet with process' environment"
),
]

# PORT: process.c rc_process
const rc_process = nothing

# PORT: process.c process_termnames
const process_termnames = Name[NAME_name]

# PORT: process.c process_decls
const process_decls = ClassDecl(
    var_process, send_process, get_process, rc_process, 1, process_termnames
)

# PORT: process.c makeClassProcess
@pce function makeClassProcess(class::Class)::status
    declareClass(class, process_decls)

    S_process.ProcessChain = globalObject(NAME_runningProcesses, GD.ClassChain)

    return SUCCEED
end

# ── process/tty stuff ───────────────────────────────────────────────────────────────────────────────────

@static if !Sys.iswindows()

    # ORIGINAL: <termios.h>: the four flag words set by copyTty, the place of c_cc, the characters by index, the size of the
    # struct and the request TCSETS (where the C library has none: TIOCSETA).
    @static if Sys.isapple()
        const TERMIOS_process = (
            word=UInt64, cc=32, size=72, tcsets=0x80487414,
            iflag=0x100 | 0x200,                        # ICRNL|IXON
            cflag=0x8000 | 0x4000 | 0x800 | 0x300 | 38400,  # CLOCAL|HUPCL|CREAD|CS8|B38400
            lflag=0x80 | 0x100 | 0x40,                  # ISIG|ICANON|ECHOCTL
            VINTR=8, VQUIT=9, VERASE=3, VKILL=5, VEOF=0, VEOL=1, VEOL2=2, VSTART=12,
            VSTOP=13,
            VSUSP=10, VREPRINT=6, VDISCARD=15, VWERASE=4, VLNEXT=14
        )
    else
        const TERMIOS_process = (
            word=UInt32, cc=17, size=60, tcsets=0x5402,
            iflag=0o400 | 0o2000,                       # ICRNL|IXON
            cflag=0o4000 | 0o2000 | 0o200 | 0o60 | 0o17, # CLOCAL|HUPCL|CREAD|CS8|B38400
            lflag=0o1 | 0o2 | 0o1000,                   # ISIG|ICANON|ECHOCTL
            VINTR=0, VQUIT=1, VERASE=2, VKILL=3, VEOF=4, VEOL=11, VEOL2=16, VSTART=8,
            VSTOP=9,
            VSUSP=10, VREPRINT=12, VDISCARD=13, VWERASE=14, VLNEXT=15
        )
    end

    # ORIGINAL: the `struct termios` of copyTty, as bytes (c_oflag, c_line and what is not named are 0).
    function termios_process()::Vector{UInt8}
        T = TERMIOS_process
        buf = zeros(UInt8, T.size)
        words = reinterpret(T.word, view(buf, 1:(4 * sizeof(T.word))))
        words[1] = T.iflag
        words[3] = T.cflag
        words[4] = T.lflag
        cc(i::Int, c::Int) = (buf[T.cc + i + 1] = c)

        cc(T.VINTR, Control(Int('C')))
        cc(T.VQUIT, Control(Int('\\')))
        cc(T.VERASE, DEL)
        cc(T.VKILL, Control(Int('U')))
        cc(T.VEOF, Control(Int('D')))
        cc(T.VEOL, Control(Int('@')))
        cc(T.VEOL2, Control(Int('@')))
        cc(T.VSTART, Control(Int('Q')))
        cc(T.VSTOP, Control(Int('S')))
        cc(T.VSUSP, Control(Int('Z')))
        cc(T.VREPRINT, Control(Int('R')))
        cc(T.VDISCARD, Control(Int('O')))
        cc(T.VWERASE, Control(Int('W')))
        cc(T.VLNEXT, Control(Int('V')))
        return buf
    end

    # PORT: process.c copyTty
    "Sets the terminal `fd` (its name is `pty`). COPY_TTY is not defined: the settings of /dev/tty are not copied."
    @pce function copyTty(p::Process, pty::String, fd::Int)::status
        buf = termios_process()

        rc = @ccall ioctl(
            fd::Cint, TERMIOS_process.tcsets::Culong; buf::Ptr{UInt8}
        )::Cint
        rc != 0 && return errorPce(p, NAME_ioctlSet, CtoName(pty), OsError_process())

        return SUCCEED
    end

end # !Sys.iswindows()
