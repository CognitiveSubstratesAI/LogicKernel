# ORIGINAL: lines 11912-12956 of terminal.c, a part of txt/terminal.jl, which includes this file and has its rules: the pty of a
# terminal (on Windows the pseudo console), its signals and its foreground process, ->receive, the client's Prolog streams, printing for
# debugging.
# UPSTREAM-PARTS: swipl-devel packages/xpce/src/txt/terminal.c @ 5d3ebfc0075c
# COPYRIGHT: Copyright (c)  1999-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: terminal.c set_stream_flags
function set_stream_flags(s::IOSTREAM, flags::UInt32)::Nothing
    SIO_ABUF = SIO_FBUF | SIO_LBUF | SIO_NBUF
    s.flags &= ~SIO_ABUF
    s.flags |= flags
    return nothing
end

# PORT: terminal.c set_stream_properties
"Prepare the terminal's client streams by setting the encoding, buffering and claim them to be tty streams."
function set_stream_properties(i::IOSTREAM, o::IOSTREAM, e::IOSTREAM)::Nothing
    i.encoding = ENC_UTF8
    o.encoding = ENC_UTF8
    e.encoding = ENC_UTF8

    i.flags &= ~SIO_BOM
    i.flags |= SIO_ISATTY

    set_stream_flags(o, SIO_LBUF | SIO_ISATTY)
    set_stream_flags(e, SIO_NBUF | SIO_ISATTY)
    return nothing
end

@static if !Sys.iswindows()

    # ── PTY CODE ────────────────────────────────────────────────────────────────────────────────────────

    # ORIGINAL: <signal.h>, <fcntl.h> and <sys/ioctl.h>. (On MacOS upstream defines SIGWINCH itself, with the same number.)
    const SIGWINCH = 28
    const O_CLOEXEC = Int(Base.Filesystem.JL_O_CLOEXEC)
    const TIOCSWINSZ = Sys.isapple() ? 0x80087467 : 0x00005414
    struct winsize
        ws_row::Cushort
        ws_col::Cushort
        ws_xpixel::Cushort
        ws_ypixel::Cushort
    end

    # ORIGINAL: tcgetattr(): the bytes of `struct termios`, whose layout is TERMIOS_process (unx/process.jl), or `nothing`.
    function tcgetattr_terminal(fd::Int)::Union{Nothing, Vector{UInt8}}
        tio = zeros(UInt8, TERMIOS_process.size)
        rc = @ccall tcgetattr(fd::Cint, tio::Ptr{UInt8})::Cint
        return rc == 0 ? tio : nothing
    end
    # ORIGINAL: `tio.c_lflag`, the fourth word.
    c_lflag_terminal(tio::Vector{UInt8})::UInt =
        UInt(
            reinterpret(TERMIOS_process.word, tio[1:(4 * sizeof(TERMIOS_process.word))])[4]
        )

    # PORT: terminal.c set_cloexec
    """
    Neither side may survive an exec(). The client hands its own descriptors to a process it starts -- a shell of shell/0 or of
    process_create/3 -- as stdin, stdout and stderr, and those it is welcome to. A copy of ours is another matter: as long as a
    child holds the master, the pty never hangs up, so the child outlives us rather than being sent the SIGHUP that closing the
    master owes it when Prolog halts.
    """
    @pce function set_cloexec(fd::Int)::Nothing
        if fd >= 0
            flags = @ccall fcntl(fd::Cint, 1::Cint)::Cint           # F_GETFD
            if flags != -1
                @ccall fcntl(fd::Cint, 2::Cint; (flags | 1)::Cint)::Cint # F_SETFD, FD_CLOEXEC
            end
        end
    end

    # PORT: terminal.c open_pty_slave
    "Open the client side of our pty."
    @pce function open_pty_slave(b::RlcData)::Int
        return open_unx(b.pty.slave_name, O_RDWR | O_NOCTTY | O_CLOEXEC, 0)
    end

    # PORT: terminal.c open_pty_client_stream
    """
    Open one of the three client streams on the slave side of our pty.

    The descriptor is read-write whichever direction the stream itself runs in. A terminal is one device that a program both reads and
    writes, and on a real one stdin, stdout and stderr are the same read-write description; code that asks the terminal a question
    relies on that. Writing the query to stdout and reading the answer from it is what termenv does (the OSC 10/11 colour queries of
    every Go TUI, `gh` among them), and a write-only stdout makes that read fail with EBADF. The answer then stays in the input queue
    and the next program to read stdin finds an escape sequence it never asked for.

    Unlike the descriptor, the stream keeps the direction asked for: only the client's stdin is an input stream. The descriptor is the
    part a child process inherits, and the part that has to look like a terminal.
    """
    @pce function open_pty_client_stream(b::RlcData, mode::String)::Union{Nothing, IOSTREAM}
        fd = open_unx(b.pty.slave_name, O_RDWR | O_NOCTTY, 0)

        fd < 0 && return nothing

        s, _ = Sfdopen(fd, mode)
        s === nothing && close_unx(fd)

        return s
    end

    # PORT: terminal.c rlc_open_pty_pair
    """
    Establish a pty pair between the xpce terminal and the client. Normally, the client is a Prolog thread, but this design also
    allows forking and attaching an arbitrary process to our xpce terminal.
    """
    @pce function rlc_open_pty_pair(b::RlcData)::Bool
        cols, rows = Ref(0), Ref(0)

        b.pty.open = false             # C: memset()
        b.pty.slave_fd = 0
        b.pty.slave_name = ""
        b.pty.watch = nothing
        b.pty.has_client_thread = false
        b.pty.client_thread = 0
        b.pty.foreground = 0
        fill!(b.pty.client_fd, -1)

        b.pty.master_fd = @ccall posix_openpt((O_RDWR | O_NOCTTY)::Cint)::Cint
        b.pty.master_fd < 0 && return errorPce(b.object, NAME_cannotOpenPty)
        set_cloexec(b.pty.master_fd)

        if (@ccall grantpt(b.pty.master_fd::Cint)::Cint) < 0
            close_unx(b.pty.master_fd)
            return errorPce(b.object, NAME_cannotGrantPty)
        end

        if (@ccall unlockpt(b.pty.master_fd::Cint)::Cint) < 0
            close_unx(b.pty.master_fd)
            return errorPce(b.object, NAME_cannotUnlockPty)
        end

        slave = @ccall ptsname(b.pty.master_fd::Cint)::Ptr{UInt8}
        if slave == C_NULL
            close_unx(b.pty.master_fd)
            return errorPce(b.object, NAME_cannotPtsname)
        end

        b.pty.slave_name = unsafe_string(slave)
        b.pty.slave_fd = open_pty_slave(b)
        if b.pty.slave_fd < 0
            close_unx(b.pty.master_fd)
            return errorPce(b.object, NAME_cannotOpenPty)
        end
        b.pty.open = true
        b.pty.watch = add_fd_to_watch(b.pty.master_fd, FD_READY_TERMINAL, b.object)
        pceRegisterConsole(waitable_t(b.pty.slave_fd), CON_DRAIN_TCFLUSH)
        rlc_pty_size(b, cols, rows)
        rlc_resize_pty(b, cols[], rows[])

        return true
    end

    # PORT: terminal.c rlc_reclaim_pty
    """
    Reconnect the client side of the pty after the kernel revoked it.

    A process that made this pty its controlling terminal -- a child of shell/1 or process_create/3 -- is the session leader of a
    session that owns a terminal, and on BSD systems, MacOS among them, the kernel revokes such a terminal when its session leader
    exits. It detaches every descriptor on the slave side from the device, in this process as well: the fds stay open, but read() and
    write() on them fail with EIO and the master sees end of file. Linux does not do this and never reaches the reconnect below.

    The device itself survives, so opening it again gives a working terminal, which we dup2() back onto the descriptors we and our
    client hold. The fd numbers stay as they were, which is what makes this repairable at all: the client's Prolog streams and the
    console we registered both remember the descriptor rather than the device.

    shell/1 does the same for its caller as soon as the child is gone (restore_ctty() in src/os/pl-os.c), because the calling thread
    is back and writing before we get to see the end of file here. This catches what it cannot: a process the client left running.

    The result is true if the pty was revoked and is now usable again.
    """
    @pce function rlc_reclaim_pty(b::RlcData)::Bool
        if !b.pty.open || b.pty.slave_fd < 0 ||
            tcgetattr_terminal(b.pty.slave_fd) !== nothing
            return false               # not revoked
        end

        fd = open_pty_slave(b)
        fd < 0 && return false

        fds = (b.pty.slave_fd, b.pty.client_fd...) # Ours and the client's three

        for f in fds                   # leave what shell/1 already did
            if f >= 0 && f != fd && tcgetattr_terminal(f) === nothing
                @ccall dup2(fd::Cint, f::Cint)::Cint
                set_cloexec(f)         # dup2() does not carry it over
            end
        end
        close_unx(fd)
        # SYNC: 11.1.0 xpce 8da83961f
        b.pty.watch !== nothing && watch_clear_eof(b.pty.watch::FDWatch) # the revoke was not the end

        @DEBUG NAME_term Cprintf(
            "%s: reclaimed revoked pty %s\n", pp(b.object), b.pty.slave_name
        )
        return true
    end

    # PORT: terminal.c rlc_close_connection
    @pce function rlc_close_connection(b::RlcData)::Nothing
        if b.pty.open
            if b.pty.watch !== nothing # the watcher closes master_fd (SYNC: 11.1.0 xpce 5a054d7be)
                remove_fd_watch_and_close(b.pty.watch::FDWatch)
                b.pty.watch = nothing
                b.pty.master_fd = -1
            end
            if b.pty.master_fd >= 0
                close_unx(b.pty.master_fd)
                b.pty.master_fd = -1
            end
            if b.pty.slave_fd >= 0     # leave to the client?
                pceUnregisterConsole(waitable_t(b.pty.slave_fd))
                close_unx(b.pty.slave_fd)
                b.pty.slave_fd = -1
            end
            fill!(b.pty.client_fd, -1)
            b.pty.open = false
        end
    end

    # PORT: terminal.c rlc_send
    """
    Write to the client. The descriptor is zero if we never opened a pty, -1 once we closed it, and both mean there is no client to
    send to. The write waits when the pty is full; `gc_safe`, as the client that has to read may be a task of this process.
    """
    function rlc_send(b::RlcData, buffer::Union{String, Vector{UInt8}}, count::Int)::Int
        if b.pty.master_fd > 0
            bytes = buffer isa String ? codeunits(buffer) : buffer
            any(in((0x0d, 0x0a)), view(bytes, 1:count)) && rlc_expect_foreground_change(b)
            return @ccall gc_safe = true write(
                b.pty.master_fd::Cint, buffer::Ptr{UInt8}, count::Csize_t
            )::Cssize_t
        else
            Cprintf("Nowhere to send data\n")
            return -1
        end
    end

    # PORT: terminal.c rlc_tty_echo
    """
    Does the line discipline echo what we send to the pty?

    Returns -1 if we cannot tell. Echo off says a client put the tty in raw mode, which is how we know it reads and displays by itself.
    """
    @pce function rlc_tty_echo(b::RlcData)::Int
        if b.pty.open && b.pty.slave_fd >= 0
            tio = tcgetattr_terminal(b.pty.slave_fd)
            tio !== nothing && return Int(c_lflag_terminal(tio) & 0x8 != 0) # ECHO
        end

        return -1
    end

    # PORT: terminal.c rlc_foreground_process
    """
    Process group that owns the pty, or 0 if there is none.

    A pty only has a foreground process group once a process made it its controlling terminal. Our own client, a Prolog thread, cannot
    do so: it shares this process, which has a terminal of its own and may run several of these windows. A process started from that
    thread does, though. See adopt_ctty() in pl-os.c and process.c.

    This makes the kernel answer whether an external process is running in this terminal, without either side telling us about it.
    """
    @pce function rlc_foreground_process(b::RlcData)::Int
        if b.pty.open
            pgid = @ccall tcgetpgrp(b.pty.master_fd::Cint)::Cint

            pgid > 0 && pgid != (@ccall getpgrp()::Cint) && return Int(pgid)
        end

        return 0
    end

    # PORT: terminal.c rlc_client_owns_terminal
    @pce function rlc_client_owns_terminal(b::RlcData)::Bool
        return rlc_foreground_process(b) > 0
    end

    @static if Sys.isapple()
        # PORT: terminal.c rlc_copy_path
        """
        Copy a path from a fixed size field of an OS struct into `buf`. The field need not be terminated, so we bound the length by its
        size. The result is false if the path does not fit; a truncated path is a different directory and thus worse than none.
        """
        function rlc_copy_path(
            buf::Vector{UInt8}, size::Int, path::AbstractVector{UInt8}, pathlen::Int
        )::Bool
            last = findfirst(==(0x00), path)
            len = last === nothing ? pathlen : last - 1

            len >= size && return false

            copyto!(buf, 1, path, 1, len)
            buf[len + 1] = 0

            return true
        end
    end

    # PORT: terminal.c rlc_foreground_directory
    """
    Working directory of the process that owns the pty.

    The foreground process group is named after its leader, so its pid is the pgid we get from the kernel. Asking the OS where that
    process is needs no cooperation from the client, unlike OSC 7, but there is no portable way to do it and some systems provide none
    at all. OpenBSD is one; there, and on Windows, OSC 7 is all we have. (Upstream also has a branch for FreeBSD and one for Solaris.)

    The result is true if `buf` was filled with the directory.
    """
    @pce function rlc_foreground_directory(b::RlcData, buf::Vector{UInt8}, size::Int)::Bool
        pid = rlc_foreground_process(b)

        pid <= 0 && return false

        @static if Sys.islinux()
            procfile = string("/proc/", pid, "/cwd")

            len = @ccall readlink(
                procfile::Cstring, buf::Ptr{UInt8}, (size - 1)::Csize_t
            )::Cssize_t
            if len > 0
                buf[len + 1] = 0
                return true
            end
        elseif Sys.isapple()
            # `struct proc_vnodepathinfo`: two times 152 bytes of `vnode_info` and a path of 1024; pvi_cdir is the first.
            vpi = zeros(UInt8, 2352)

            rc = @ccall proc_pidinfo(
                pid::Cint, 9::Cint, 0::UInt64, vpi::Ptr{UInt8}, 2352::Cint
            )::Cint                    # PROC_PIDVNODEPATHINFO
            rc == 2352 && return rlc_copy_path(buf, size, view(vpi, 153:1176), 1024)
        end

        return false
    end

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c rlc_foreground_command
    """
    Name of the program that owns the pty: what the OS calls the leader of the foreground process group. Like
    rlc_foreground_directory() this needs no cooperation from the client. The name is the one the kernel keeps for the process, which
    is short (15 bytes on Linux) and for a script is the name of the script rather than of its interpreter. (Upstream also has a
    branch for FreeBSD.)

    The result is true if `buf` was filled with the name.
    """
    @pce function rlc_foreground_command(b::RlcData, buf::Vector{UInt8}, size::Int)::Bool
        pid = rlc_foreground_process(b)

        (pid <= 0 || size == 0) && return false

        @static if Sys.islinux()
            procfile = string("/proc/", pid, "/comm")
            fd = open_unx(procfile, O_RDONLY, 0)
            if fd >= 0
                len = @ccall read(fd::Cint, buf::Ptr{UInt8}, (size - 1)::Csize_t)::Cssize_t

                close_unx(fd)
                len > 0 && buf[len] == UInt8('\n') && (len -= 1)
                if len > 0
                    buf[len + 1] = 0
                    return true
                end
            end
        elseif Sys.isapple()
            (@ccall proc_name(pid::Cint, buf::Ptr{UInt8}, size::UInt32)::Cint) > 0 &&
                return true
        end

        return false
    end

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c rlc_check_foreground
    "Send ->foreground_changed if another program holds the terminal than when we last looked."
    @pce function rlc_check_foreground(b::RlcData)::Nothing
        pgid = rlc_foreground_process(b)

        if pgid != b.pty.foreground && b.object !== nothing
            b.pty.foreground = pgid
            sendPCE(b.object, NAME_foregroundChanged)
        end
    end

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c FOREGROUND_DELAY
    const FOREGROUND_DELAY = 0.25      # seconds

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c rlc_expect_foreground_change
    """
    A line was sent, which may make the client start a program. It takes the terminal some time after the line arrives, and need not
    write anything when it does, so we look again a little later.
    """
    @pce function rlc_expect_foreground_change(b::RlcData)::Nothing
        ti = b.object

        ti === nothing && return nothing
        if isNil(ti.foreground_timer)
            @assign ti foreground_timer newObject(
                GD.ClassTimer, toNum(FOREGROUND_DELAY),
                newObject(GD.ClassMessage, ti, NAME_checkForeground)
            )
        end
        startTimer(ti.foreground_timer, NAME_once, DEFAULT)
    end

    # PORT: terminal.c rlc_signal_char
    """
    Character that makes the line discipline raise `which` (VINTR, VSUSP, ...) in the client, or -1 if the client turned signal
    generation off. The master side reports the settings of the slave.
    """
    @pce function rlc_signal_char(b::RlcData, which::Int)::Int
        if b.pty.open
            tio = tcgetattr_terminal(b.pty.master_fd)
            isig = Sys.isapple() ? 0x80 : 0x01
            if tio !== nothing && c_lflag_terminal(tio) & isig != 0
                return Int(tio[TERMIOS_process.cc + which + 1])
            end
        end

        return -1
    end

    # PORT: terminal.c rlc_interrupt_char
    @pce function rlc_interrupt_char(b::RlcData)::Int
        return rlc_signal_char(b, TERMIOS_process.VINTR)
    end

    # PORT: terminal.c rlc_suspend_char
    @pce function rlc_suspend_char(b::RlcData)::Int
        return rlc_signal_char(b, TERMIOS_process.VSUSP)
    end

    # PORT: terminal.c receiveTerminalImage
    """
    Process what the client wrote. Each event used to take one chunk, so a client that writes a lot had us redraw after every 4K: the
    event loop paints whenever it finds nothing queued. Instead, take all the watcher has buffered, for at most PTY_DRAIN_MS so that
    the screen still moves and keys get through while output pours in. What is left raises another event; see processed_fd_watch().
    """
    @pce function receiveTerminalImage(ti::TerminalImage)::status
        buf = Vector{UInt8}(undef, PTY_READ_CHUNK)
        b = ti.data::RlcData
        start = mclock()

        while true
            # The watcher thread has already read this; see watch_fill(). Doing the read here would make the main thread the only
            # drainer of the pty, so a main-thread write that fills it could never complete.
            count = read_watch(b.pty.watch::FDWatch, buf, PTY_READ_CHUNK)
            count < 0 && break         # nothing buffered right now
            count == 0 && rlc_reclaim_pty(b) && return SUCCEED # revoked rather than closed
            @TRY processClientOutputTerminalImage(ti, buf, count)
            mclock() - start >= PTY_DRAIN_MS && break
        end

        b = ti.data
        b !== nothing && rlc_check_foreground(b) # the output may have closed us

        return SUCCEED
    end

    # PORT: terminal.c rlc_resize_pty
    @pce function rlc_resize_pty(b::RlcData, cols::Int, rows::Int)::Nothing
        if b.pty.open && !isempty(b.pty.slave_name)
            fd = open_unx(b.pty.slave_name, O_RDWR | O_NOCTTY, 0)
            if fd >= 0
                area = (b.object::TerminalImage).area
                ws = Ref(
                    winsize(
                        rows % Cushort, cols % Cushort, valInt(area.w) % Cushort,
                        valInt(area.h) % Cushort
                    )
                )
                rc = @ccall ioctl(fd::Cint, TIOCSWINSZ::Culong; ws::Ptr{winsize})::Cint
                if rc == 0
                    @DEBUG NAME_term Cprintf("Updated size to %dx%d\n", cols, rows)
                end
                close_unx(fd)
                # EPILOG_NO_SIGWINCH keeps the signal in: that is the path a Windows console is always on, and the one a lost
                # signal leaves us on, where libedit has to notice the new size by polling it (see terminal_size_changed() in
                # packages/libedit/libedit4pl.c). The terminal test suite runs itself over it that way.
                if b.pty.has_client_thread &&
                    (@ccall getenv("EPILOG_NO_SIGWINCH"::Cstring)::Ptr{UInt8}) == C_NULL
                    @ccall pthread_kill(b.pty.client_thread::UInt, SIGWINCH::Cint)::Cint
                end
            end
        end
    end

    # PORT: terminal.c getPrologStreamTerminalImage
    "Used by pce_open_terminal_image/4 to get the IO streams of the PTY client side."
    function getPrologStreamTerminalImage(
        obj, in_::Ref{Union{Nothing, IOSTREAM}}, out::Ref{Union{Nothing, IOSTREAM}},
        err::Ref{Union{Nothing, IOSTREAM}}
    )::Bool
        if instanceOfObject(obj, GD.ClassTerminalImage)
            b = TerminalImage(obj).data::RlcData

            !b.pty.open && !rlc_open_pty_pair(b) && return false

            i = open_pty_client_stream(b, "r")
            o = open_pty_client_stream(b, "w")
            e = open_pty_client_stream(b, "w")

            if i !== nothing && o !== nothing && e !== nothing
                set_stream_properties(i, o, e)

                in_[] = i
                out[] = o
                err[] = e
                b.pty.client_fd[1] = Sfileno(i) # to reclaim after a revoke
                b.pty.client_fd[2] = Sfileno(o)
                b.pty.client_fd[3] = Sfileno(e)
                b.pty.client_thread = @ccall pthread_self()::UInt
                b.pty.has_client_thread = true
                add_client_terminal(b, o, e)
                # (C prints PL_thread_self(), which here wants the engine)
                @DEBUG NAME_term Cprintf(
                    "Registered client thread %d (%s)\n", Threads.threadid(),
                    string(b.pty.client_thread; base=16)
                )
                return true
            end

            i !== nothing && Sclose(i)
            o !== nothing && Sclose(o)
            e !== nothing && Sclose(e)
        end

        return false
    end

else

    # ── WINDOWS: THE PSEUDO CONSOLE ─────────────────────────────────────────────────────────────────────

    # PORT: terminal.c PIPE_SIZE
    const PIPE_SIZE = 8192

    # ORIGINAL: <consoleapi.h>: COORD, CreatePseudoConsole() (0 is S_OK), ResizePseudoConsole(), ClosePseudoConsole().
    struct COORD_terminal
        X::Cshort
        Y::Cshort
    end
    CreatePseudoConsole(
        size::COORD_terminal, hIn::Ptr{Cvoid}, hOut::Ptr{Cvoid}, hpc::Ref{Ptr{Cvoid}}
    )::Int32 =
        @ccall "kernel32".CreatePseudoConsole(
            size::COORD_terminal, hIn::Ptr{Cvoid}, hOut::Ptr{Cvoid}, 0::UInt32,
            hpc::Ptr{Ptr{Cvoid}}
        )::Int32
    ClosePseudoConsole(hpc::Ptr{Cvoid})::Nothing =
        @ccall "kernel32".ClosePseudoConsole(hpc::Ptr{Cvoid})::Cvoid

    # PORT: terminal.c rlc_create_pipes
    @pce function rlc_create_pipes(b::RlcData)::Bool
        con = b.ptycon
        con.hIn != C_NULL && con.hOut != C_NULL && return true

        FILE_FLAG_OVERLAPPED = 0x40000000
        in_, taskout, taskin, out = (Ref{Ptr{Cvoid}}(C_NULL) for _ in 1:4)
        ok =
            CreatePipeEx(in_, taskout, C_NULL, PIPE_SIZE, FILE_FLAG_OVERLAPPED, 0) &&
            CreatePipeEx(
                taskin, out, C_NULL, PIPE_SIZE, FILE_FLAG_OVERLAPPED, FILE_FLAG_OVERLAPPED
            )
        in_[] != C_NULL && (con.hIn=in_[]; con.hTaskOut=taskout[])
        taskin[] != C_NULL && (con.hTaskIn=taskin[]; con.hOut=out[])
        if !ok
            Cprintf("Failed to create ptyCon pipes\n")
            return false
        end

        con.watchIn = add_pipe_to_watch(con.hIn, FD_READY_TERMINAL, b.object)
        con.watchOut = add_out_pipe_to_watch(con.hOut)

        return true
    end

    # PORT: terminal.c rlc_open_pty_pair
    @pce function rlc_open_pty_pair(b::RlcData)::Bool
        cols, rows = Ref(0), Ref(0)

        rlc_create_pipes(b) || return false

        rlc_pty_size(b, cols, rows)
        size = COORD_terminal(cols[] % Cshort, rows[] % Cshort)
        hpc = Ref{Ptr{Cvoid}}(C_NULL)
        if CreatePseudoConsole(size, b.ptycon.hTaskIn, b.ptycon.hTaskOut, hpc) != 0
            Cprintf("Failed to create PtyCon\n")
            return false
        end
        b.ptycon.hPC = hpc[]

        @DEBUG NAME_term Cprintf("Created PtyCon for %s\n", pp(b.object))
        return true
    end

    # ── PSEUDO CONSOLE CLIENTS ──────────────────────────────────────────────────────────────────────────

    # A process started by the Prolog thread of this terminal -- by shell/1 or process_create/3 -- must run on the terminal rather than
    # on a redirected pipe. It does so by attaching to our pseudo console, which it reaches through Swinpseudoconsole() on the streams it
    # was handed. See System() in src/pl-nt.c.
    #
    # The console cannot simply stay open: it reads b->ptycon.hTaskIn, the same end of the pipe the Prolog thread reads, so the two would
    # race for the terminal's input. It therefore lives no longer than the clients that asked for it, which is safe because the Prolog
    # thread is inside System() the whole time.
    #
    # The streams are made by Swin_open_handle() and so carry the plain file functions. We hand them a control function that adds
    # SIO_[GET|REL]WINPSEUDOCONSOLE and passes everything else on. It receives the stream's handle, an fd, hence the registry below.

    # PORT: terminal.c pty_client
    "`next` of C is the order in `pty_clients`, the newest first."
    struct pty_client
        fd::Int                        # fd of the client stream
        data::RlcData                  # terminal it belongs to
    end
    # PORT: terminal.c pty_clients
    const pty_clients = pty_client[]

    # PORT: terminal.c pty_client_data
    function pty_client_data(handle::Int)::Union{Nothing, RlcData}
        for c in pty_clients
            c.fd == handle && return c.data
        end

        return nothing
    end

    # PORT: terminal.c claim_pseudo_console
    "Claim the pseudo console, creating it if we are the first."
    function claim_pseudo_console(b::RlcData, hpc::Ref{Ptr{Cvoid}})::Int
        if b.ptycon.hPC == C_NULL
            size = COORD_terminal(b.width % Cshort, b.window_size % Cshort) # the visible window
            made = Ref{Ptr{Cvoid}}(C_NULL)

            if CreatePseudoConsole(size, b.ptycon.hTaskIn, b.ptycon.hTaskOut, made) != 0
                Cprintf("Failed to create PtyCon for a client\n")
                return -1
            end
            b.ptycon.hPC = made[]
            b.ptycon.hPC_ours = true
        end

        b.ptycon.hPC_refs += 1
        hpc[] = b.ptycon.hPC
        @DEBUG NAME_term Cprintf(
            "Claimed PtyCon of %s (%d refs)\n", pp(b.object), b.ptycon.hPC_refs
        )

        return 0
    end

    # PORT: terminal.c end_console_session
    """
    End of a console session.

    A real console owns the screen buffer the application draws on: when the application goes away the buffer dies with it and the one
    underneath comes back, which is why `less` leaves a Windows console as it found it without sending anything. A pseudo console does
    not do that for us, and once it is closed there is nobody left to send the sequences either, so the terminal sends them to itself.

    Everything here is a no-op unless the client changed it, and it goes through the Prolog thread's own output stream rather than
    through the screen model: the model belongs to the thread that reads the pipe.
    """
    function end_console_session(b::RlcData)::Nothing
        reset = string(
            "\e[?25h",                 # caret visible
            "\e[0m",                   # default attributes
            "\e[r",                    # the whole screen scrolls
            "\e[?1l",                  # normal cursor keys
            "\e[?9l\e[?1000l",         # no mouse reports
            "\e[?1002l\e[?1003l",
            "\e[?2004l",               # no bracketed paste
            # the normal screen, and last of all: it brings the caret back with it, and DECSTBM above homes the caret
            "\e[?1049l"
        )
        out = b.ptycon.pl_streams[2]

        if out !== nothing
            Sfputs(reset, out)
            Sflush(out)
        end
        return nothing
    end

    # PORT: terminal.c release_pseudo_console
    function release_pseudo_console(b::RlcData)::Bool
        if b.ptycon.hPC_refs > 0
            b.ptycon.hPC_refs -= 1
            if b.ptycon.hPC_refs == 0 && b.ptycon.hPC_ours
                ClosePseudoConsole(b.ptycon.hPC) # give the pipe back to Prolog
                b.ptycon.hPC = C_NULL
                b.ptycon.hPC_ours = false
                @DEBUG NAME_term Cprintf("Closed PtyCon of %s\n", pp(b.object))
                end_console_session(b) # ... and the screen with it
            end
        end

        return false
    end

    # PORT: terminal.c pty_control
    # DIVERGES: the function set of a kernel stream is a value of an enumeration (src/os/pl-stream.jl), not a table of C functions, so
    # C's `pty_functions` cannot be put on a stream. The two actions are this function's; every other one is answered by the stream
    # itself. Windows only: no test can pin it on the machines the tests run on.
    function pty_control(handle::Int, claim::Bool, arg::Ref{Ptr{Cvoid}})::Int
        b = pty_client_data(handle)
        b === nothing && return -1
        return claim ? claim_pseudo_console(b, arg) : Int(release_pseudo_console(b))
    end

    # PORT: terminal.c register_client_stream
    function register_client_stream(b::RlcData, s::IOSTREAM)::Nothing
        fd = Sfileno(s)

        fd < 0 && return nothing

        pushfirst!(pty_clients, pty_client(fd, b))
        return nothing
    end

    # PORT: terminal.c register_client_streams
    function register_client_streams(
        b::RlcData, i::IOSTREAM, o::IOSTREAM, e::IOSTREAM
    )::Nothing
        register_client_stream(b, i)
        register_client_stream(b, o)
        register_client_stream(b, e)
        return nothing
    end

    # PORT: terminal.c unregister_client_streams
    function unregister_client_streams(b::RlcData)::Nothing
        filter!(c -> c.data !== b, pty_clients)
        return nothing
    end

    # PORT: terminal.c getPrologStreamTerminalImage
    "Get the Prolog streams for the terminal I/O."
    function getPrologStreamTerminalImage(
        obj, in_::Ref{Union{Nothing, IOSTREAM}}, out::Ref{Union{Nothing, IOSTREAM}},
        err::Ref{Union{Nothing, IOSTREAM}}
    )::Bool
        if instanceOfObject(obj, GD.ClassTerminalImage)
            b = TerminalImage(obj).data::RlcData

            rlc_create_pipes(b) || return false

            if b.ptycon.hTaskError == C_NULL
                self = @ccall "kernel32".GetCurrentProcess()::Ptr{Cvoid}
                dup = Ref{Ptr{Cvoid}}(C_NULL)
                ok = @ccall "kernel32".DuplicateHandle(
                    self::Ptr{Cvoid}, b.ptycon.hTaskOut::Ptr{Cvoid}, self::Ptr{Cvoid},
                    dup::Ptr{Ptr{Cvoid}},
                    0::UInt32, 1::Cint, 2::UInt32
                )::Cint                # DUPLICATE_SAME_ACCESS
                if ok == 0
                    Cprintf("Failed to dup out to error\n")
                    return false
                end
                b.ptycon.hTaskError = dup[]

                i = Swin_open_handle(b.ptycon.hTaskIn, "r")
                o = Swin_open_handle(b.ptycon.hTaskOut, "w")
                e = Swin_open_handle(b.ptycon.hTaskError, "w")

                if i !== nothing && o !== nothing && e !== nothing
                    cols, rows = Ref(0), Ref(0)

                    set_stream_properties(i, o, e)
                    rlc_pty_size(b, cols, rows) # the window may have its size
                    Ssetttysize(o, cols[] % Int16, rows[] % Int16) # already; resizes come later
                    b.ptycon.pl_streams[1] = i
                    b.ptycon.pl_streams[2] = o
                    b.ptycon.pl_streams[3] = e
                    register_client_streams(b, i, o, e)
                    add_client_terminal(b, o, e)

                    in_[] = i
                    out[] = o
                    err[] = e
                    return true
                end

                i !== nothing && Sclose(i)
                o !== nothing && Sclose(o)
                e !== nothing && Sclose(e)
            end
        end

        return false
    end

    # PORT: terminal.c closeHandlePtr
    "Close the handle in the field `f` of `con` and clear the field."
    function closeHandlePtr(con::rlc_ptycon, f::Symbol)::Nothing
        h = getfield(con, f)::Ptr{Cvoid}
        if h != C_NULL
            setfield!(con, f, C_NULL)
            @ccall "kernel32".CloseHandle(h::Ptr{Cvoid})::Cint
        end
        return nothing
    end

    # PORT: terminal.c rlc_close_connection
    @pce function rlc_close_connection(b::RlcData)::Nothing
        con = b.ptycon
        if con.watchIn !== nothing
            remove_fd_watch(con.watchIn)
            con.watchIn = nothing
        end
        if con.watchOut !== nothing
            remove_fd_watch(con.watchOut)
            con.watchOut = nothing
        end
        h = con.hPC
        if h != C_NULL
            con.hPC = C_NULL
            con.hPC_refs = 0
            con.hPC_ours = false
            ClosePseudoConsole(h)
        end
        unregister_client_streams(b)
        closeHandlePtr(con, :hIn)
        closeHandlePtr(con, :hOut)
        closeHandlePtr(con, :hTaskIn)
        closeHandlePtr(con, :hTaskOut)
        closeHandlePtr(con, :hTaskError)
        fill!(con.pl_streams, nothing)
    end

    # PORT: terminal.c rlc_send
    function rlc_send(b::RlcData, buffer::Union{String, Vector{UInt8}}, count::Int)::Int
        @DEBUG NAME_term Cprintf(
            "Sending %d bytes to %s\n", count, string(UInt(b.ptycon.hOut); base=16)
        )
        if b.ptycon.hOut != C_NULL
            bytes = buffer isa String ? Vector{UInt8}(buffer) : buffer
            return write_watch(b.ptycon.watchOut::FDWatch, bytes, count)
        else
            Cprintf("%s: nowhere to send data\n", pp(b.object))
            return -1
        end
    end

    # PORT: terminal.c rlc_foreground_process
    """
    A pseudo console has no foreground process group to ask about, and no process id to report either: the console is made here, but the
    process put on it is created by whoever claimed it. What we do know is that somebody holds the console, which is what the keyboard
    has to go by.
    """
    @pce function rlc_foreground_process(b::RlcData)::Int
        return 0                       # no pid to give; see <-foreground_process
    end

    # PORT: terminal.c rlc_foreground_directory
    """
    Without a pid there is nobody to ask about, and Windows has no supported way to read another process' directory anyway. Here OSC 7 or
    OSC 9;9 is the only route; see <-working_directory.
    """
    @pce function rlc_foreground_directory(b::RlcData, buf::Vector{UInt8}, size::Int)::Bool
        return false
    end

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c rlc_foreground_command
    @pce function rlc_foreground_command(b::RlcData, buf::Vector{UInt8}, size::Int)::Bool
        return false
    end

    # SYNC: 11.1.0 xpce f3f062c63
    # PORT: terminal.c rlc_check_foreground
    "No process groups, so nothing ever changes; see rlc_foreground_process()"
    @pce function rlc_check_foreground(b::RlcData)::Nothing
        return nothing
    end

    # PORT: terminal.c rlc_client_owns_terminal
    @pce function rlc_client_owns_terminal(b::RlcData)::Bool
        return b.ptycon.hPC_refs > 0
    end

    # PORT: terminal.c rlc_tty_echo
    "The echo belongs to the console mode of the client that attached to the pseudo console. We hold no handle on it."
    @pce function rlc_tty_echo(b::RlcData)::Int
        return -1
    end

    # PORT: terminal.c rlc_interrupt_char
    """
    The console turns this into a Ctrl+C for whatever runs on it, the same way the line discipline raises SIGINT on POSIX.
    """
    @pce function rlc_interrupt_char(b::RlcData)::Int
        return rlc_client_owns_terminal(b) ? 3 : -1
    end

    # PORT: terminal.c rlc_suspend_char
    @pce function rlc_suspend_char(b::RlcData)::Int
        return -1
    end

    # PORT: terminal.c receiveTerminalImage
    @pce function receiveTerminalImage(ti::TerminalImage)::status
        buf = Vector{UInt8}(undef, PIPE_READ_CHUNK)
        b = ti.data::RlcData
        rc = read_watch(b.ptycon.watchIn::FDWatch, buf, PIPE_READ_CHUNK)

        rc == -2 && return SUCCEED     # nothing, but not EOF (SYNC 11.0.4: a193944c8)

        return processClientOutputTerminalImage(ti, buf, rc)
    end

    # PORT: terminal.c rlc_resize_pty
    @pce function rlc_resize_pty(b::RlcData, cols::Int, rows::Int)::Nothing
        if b.ptycon.hPC != C_NULL
            size = COORD_terminal(cols % Cshort, rows % Cshort)
            @ccall "kernel32".ResizePseudoConsole(
                b.ptycon.hPC::Ptr{Cvoid}, size::COORD_terminal
            )::Int32
        else
            out = b.ptycon.pl_streams[2]
            out !== nothing && Ssetttysize(out, cols % Int16, rows % Int16)
            @DEBUG NAME_term Cprintf("%s: resized to %dx%d\n", pp(b.object), cols, rows)
        end
    end

    # PORT: terminal.c launchTerminalImage
    "Start a process on the pseudo console. The structs are written as the 64-bit bytes of <processthreadsapi.h>."
    @pce function launchTerminalImage(ti::TerminalImage, cmdline::CharArray)::status
        b = ti.data::RlcData

        b.ptycon.hPC == C_NULL && !rlc_open_pty_pair(b) && return FAIL

        attrSize = Ref{Csize_t}(0)
        @ccall "kernel32".InitializeProcThreadAttributeList(
            C_NULL::Ptr{Cvoid}, 1::UInt32, 0::UInt32, attrSize::Ptr{Csize_t}
        )::Cint
        attrs = zeros(UInt8, attrSize[])
        if (@ccall "kernel32".InitializeProcThreadAttributeList(
            attrs::Ptr{UInt8}, 1::UInt32, 0::UInt32, attrSize::Ptr{Csize_t}
        )::Cint) == 0
            Cprintf("Failed to create thread attribute list\n")
            return FAIL
        end
        if (@ccall "kernel32".UpdateProcThreadAttribute(
            attrs::Ptr{UInt8}, 0::UInt32, 0x00020016::Csize_t, b.ptycon.hPC::Ptr{Cvoid},
            sizeof(Ptr{Cvoid})::Csize_t, C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Csize_t}
        )::Cint) == 0                  # PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE
            Cprintf("Failed to set hPC in thread attribute list\n")
            return FAIL
        end

        command = charArrayToWC(cmdline, nothing)
        si = zeros(UInt8, 112)         # STARTUPINFOEXW: 104 bytes, of which the first four are `cb`, and lpAttributeList
        pi_ = zeros(UInt8, 24)         # PROCESS_INFORMATION
        ok = GC.@preserve attrs begin
            reinterpret(UInt32, view(si, 1:4))[1] = 112
            reinterpret(UInt, view(si, 105:112))[1] = UInt(pointer(attrs))
            @ccall "kernel32".CreateProcessW(
                C_NULL::Ptr{Cwchar_t}, command::Ptr{Cwchar_t}, C_NULL::Ptr{Cvoid},
                C_NULL::Ptr{Cvoid}, 1::Cint,
                0x00080000::UInt32, C_NULL::Ptr{Cvoid}, C_NULL::Ptr{Cwchar_t},
                si::Ptr{UInt8}, pi_::Ptr{UInt8}
            )::Cint                    # EXTENDED_STARTUPINFO_PRESENT
        end

        @ccall "kernel32".DeleteProcThreadAttributeList(attrs::Ptr{UInt8})::Cvoid
        @DEBUG NAME_term Cprintf("Started process %s on %s\n", pp(cmdline), pp(ti))
        return ok != 0
    end
end

# ── DEBUG PRINT ─────────────────────────────────────────────────────────────────────────────────────────

# PORT: terminal.c Dprint_links
@pce function Dprint_links(tl::RlcTextLine, msg::String)::Nothing
    hr = tl.links
    if hr !== nothing
        Cprintf("%03d %s:", tl.line_no, msg)
        while hr !== nothing
            Cprintf(
                " 0x%s = %d(%d) -> %s", string(objectid(hr); base=16), hr.start, hr.length,
                strName(TCHAR2Name(hr.link))
            )
            hr = hr.next
        end
        Cprintf("\n")
    end
end

# PORT: terminal.c Dprint_line
@pce function Dprint_line(tl::RlcTextLine, links::Bool)::Nothing
    buf = Vector{UInt8}(undef, 4096)
    o = 1

    x = 0
    while x < tl.size && o < 4096 - 6  # room for a character
        o = utf8_put_char(buf, o, (tl.text::Vector{text_char_terminal})[x + 1].code)
        x += 1
    end
    Cprintf("%03d: (%03d) \"%s\"\n", tl.line_no, tl.size, String(buf[1:(o - 1)]))
    links && tl.links !== nothing && Dprint_links(tl, "  links")
end

# PORT: terminal.c Dprint_lines
@pce function Dprint_lines(b::RlcData, from::Int, to::Int)::Nothing
    while true
        Dprint_line(b.lines[from + 1], true)

        from == to && break
        from = NextLine(b, from)
    end
end

# PORT: terminal.c Dprint_chr
@pce function Dprint_chr(chr::Int)::Nothing
    if chr >= Int(' ') && chr <= 127
        Cprintf("%c", chr)
    elseif chr == 27                   # ESC
        Cprintf("\\\\e")
    elseif chr == 13
        Cprintf("\\\\r")
    elseif chr == 10
        Cprintf("\\\\n")
    elseif chr == 9
        Cprintf("\\\\t")
    else
        Cprintf("\\\\u%04x", chr)
    end
end

# PORT: terminal.c Dprint_csi
"""
Report a sequence we parsed but do not act on. A terminal is expected to ignore what it does not know, quietly: the stream belongs to the
application, and writing our own notes into it corrupts the screen we are trying to paint.
"""
@pce function Dprint_csi(b::RlcData, chr::Int)::Nothing
    @DEBUG NAME_term begin
        Cprintf("Unknown ANSI CSI: \\\\e[")
        for i in 0:(b.argc - 1)
            Cprintf("%s%d", i == 0 ? "" : ";", b.argv[i + 1])
        end
        Cprintf("%c\n", chr)
    end
end
