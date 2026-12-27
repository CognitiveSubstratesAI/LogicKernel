# UPSTREAM: swipl-devel src/os/pl-os.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/pl-os.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2023, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# THE OPERATING-SYSTEM LAYER (pl-os.c), since Y1: the clocks (`CpuTime`, `WallTime`),
# the process environment (`getenv3`, `Setenv`, `Unsetenv`) and `Pause`, which getenv/2, setenv/2,
# unsetenv/1, get_time/1, sleep/1, shell/2 (`System`, src/pl-sys.jl) and statistics/2 (src/pl-prims.jl) call.
#
# The C library is called with `ccall`, as upstream calls it (`clock_gettime`, `setenv`, `unsetenv`, and `getpwnam` for `~user` in
# `expandVars`): for the nanosecond clocks Julia does not give, and for the exact `errno` upstream reports. Each is on
# the unchecked-access allowlist (test/test_type_discipline.jl, "os/pl-os.jl ccall"; `getpwnam`'s pw_dir read is "os/pl-os.jl
# unsafe_load" and "os/pl-os.jl unsafe_string", D-0752 (1)).
#
# Since R2 LB2b: the file-name functions at the end of the file (`canonicaliseFileName`, `AbsoluteFile`, `PL_cwd`, `ChDir`, …).
# Since R2 TOP1b: the terminal mode a stream records (`TTY_COOKED`, `TTY_RAW`, `TTY_SAVE`, `Sttymode`, `Sset_ttymode`); the kernel
# keeps the mode as the `SIO_RAW` flag; since S13EI `PushTty`/`PopTty` set the terminal's settings when the stream has a descriptor.
# Since W12-TMPFILES: the temporary-file registry at the end of the file (`TemporaryFile`, `DeleteTemporaryFile`, `RemoveTemporaryFiles`).
# Since INIT16: `setRandom` and `_PL_Random` (the generator over `srandom`/`random`); the table of canonical directories is the one above (`initExpand!` fills it,
# `cleanupExpand!` frees it), and `cleanupOs` takes the local data.
# Since INIT17: the terminal functions (`GetTtyState`, `SetTtyState`, `adopt_ctty`, `save_ctty`, `close_ctty`, `restore_ctty`; end of file).
# Since INIT12: `clock_jitter`, `Getenv`, `okToExec`, `Which`, `findExecutable`, `initOs` and
# their neighbours (end of file). Left out here: the rest of pl-os.c (the signals), the Windows and HAVE_TIMES branches.

# ORIGINAL (Y1): the C library the clocks and the environment call (glibc's soname), as `LIBM` is libm's.
"The C library the OS layer calls (glibc's soname)."
const LIBC = "libc.so.6"

# PORT: pl-os.h CPU_USER
"Which CPU time `CpuTime` and `ThreadCPUTime` (src/pl-thread.jl) return: the user's (pl-os.h `CPU_USER`)."
const CPU_USER = 0
# PORT: pl-os.h CPU_SYSTEM
"Which CPU time `CpuTime` and `ThreadCPUTime` (src/pl-thread.jl) return: the system's (pl-os.h `CPU_SYSTEM`)."
const CPU_SYSTEM = 1

# ORIGINAL (Y1): Linux's `clockid_t` values (<time.h>), which `clock_gettime` takes.
"`CLOCK_REALTIME` (Linux)."
const CLOCK_REALTIME = Cint(0)
"`CLOCK_PROCESS_CPUTIME_ID` (Linux)."
const CLOCK_PROCESS_CPUTIME_ID = Cint(2)
"`CLOCK_THREAD_CPUTIME_ID` (Linux)."
const CLOCK_THREAD_CPUTIME_ID = Cint(3)

# ORIGINAL (Y1): `clock_gettime(clock, &ts)` and `timespec_to_double(ts)` (pl-os.c's macro) in one: the clock in
# seconds, `nothing` when the call fails. The `struct timespec` of 64-bit Linux is two `Int64`s.
"The time of the clock `clock` in seconds, or `nothing` when `clock_gettime` fails."
function _clock_gettime(clock::Cint)::Union{Nothing, Float64}
    ts = Ref((Int64(0), Int64(0)))
    rc = ccall((:clock_gettime, LIBC), Cint, (Cint, Ref{NTuple{2, Int64}}), clock, ts)
    rc == 0 || return nothing
    sec, nsec = ts[]
    return Float64(sec) + Float64(nsec) / 1000000000.0      # timespec_to_double
end

# PORT: pl-os.c CpuTime
# DIVERGES: the `CLOCK_PROCESS_CPUTIME_ID` branch only (the `times()` and wall-clock branches are for
# platforms without it); the user and system time are one (the clock's: `which` is not read), as
# upstream's. `clock_jitter` (the `mitigate_spectre` flag) needs the engine: the method with `ld` applies it, the one without is for a
# caller that has no engine.
"""
    CpuTime(ld, which) -> Float64
    CpuTime(which) -> Float64

The CPU seconds the whole process has used (pl-os.c; `which` is `CPU_USER` or `CPU_SYSTEM`, which the
`clock_gettime` branch does not tell apart).
"""
function CpuTime(which::Int)::Float64
    t = _clock_gettime(CLOCK_PROCESS_CPUTIME_ID)                 # if clock_gettime(...) == 0
    return t === nothing ? 0.0 : t
end
CpuTime(ld::PL_local_data, which::Int)::Float64 = clock_jitter(ld, CpuTime(which))

# PORT: pl-os.c WallTime
# DIVERGES: `clock_jitter` (the `mitigate_spectre` flag) needs the engine: the method with `ld` applies it, the one without is for a
# caller that has no engine.
"The seconds since the Epoch, to the nanosecond (`clock_gettime(CLOCK_REALTIME)`, pl-os.c)."
function WallTime()::Float64
    t = _clock_gettime(CLOCK_REALTIME)
    return t === nothing ? time() : t           # (no fallback upstream: the call cannot fail)
end
WallTime(ld::PL_local_data)::Float64 = clock_jitter(ld, WallTime())

# PORT: pl-os.c getenv3
# DIVERGES: returns the value, or `nothing` where upstream returns `(size_t)-1` and copies into `buf`:
# Julia's `ENV` reads the process environment (`uv_os_getenv`). An empty name or one containing `=` is
# not found, as `getenv(3)` finds none.
"The value of the environment variable `name`, or `nothing` when it is not set (pl-os.c)."
function getenv3(name::String)::Union{Nothing, String}
    isempty(name) && return nothing
    return get(ENV, name, nothing)
end

# PORT: pl-os.c Setenv
# DIVERGES: `ld` is an argument, the error is raised in it; `setenv(3)` is `ccall`ed (not `putenv`), as
# upstream's HAVE_SETENV branch, so `errno` (`EINVAL` for an empty name or one with `=`) is upstream's.
"""
    Setenv(ld, name, value) -> Bool

Set the environment variable `name` to `value`; on failure raise `system_error` with the text of `errno`
(pl-os.c).
"""
function Setenv(ld::PL_local_data{T}, name::String, value::String)::Bool where {T}
    rc = ccall((:setenv, LIBC), Cint, (Cstring, Cstring, Cint), name, value, 1)
    if rc != 0
        return PL_error(ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "setenv", Int(Base.Libc.errno()))
    end
    return true
end

# PORT: pl-os.c Unsetenv
# DIVERGES: `ld` is an argument, the error is raised in it; `unsetenv(3)` is `ccall`ed, as upstream's
# HAVE_UNSETENV branch without VOID_UNSETENV.
"""
    Unsetenv(ld, name) -> Bool

Delete the environment variable `name`; on failure raise `system_error` with the text of `errno` (pl-os.c).
"""
function Unsetenv(ld::PL_local_data{T}, name::String)::Bool where {T}
    rc = ccall((:unsetenv, LIBC), Cint, (Cstring,), name)
    if rc < 0
        return PL_error(
            ld, "", 0, MSG_ERRNO, ERR_SYSCALL, "unsetenv", Int(Base.Libc.errno())
        )
    end
    return true
end

# ORIGINAL (LOCGAP1): upstream's `char **environ`, a NULL-terminated array of "name=value" strings: a vector whose entries
# end at the first `nothing`, as `growEnviron` and `setEntry` (the branch without `setenv` and `putenv`) read and write it.
"The environment array of the non-`setenv` branch of pl-os.c: strings up to the first `nothing`."
const EnvironArray = Vector{Union{Nothing, String}}

# ORIGINAL (LOCGAP1): the two statics of `growEnviron` (`filled`, `size`), owned by the caller: `size` is -1 until the first
# grow and after a reset; module-level mutable state is not allowed (tools/lint_globals.jl).
"The state of `growEnviron`: the number of entries (`filled`) and the allocated size (`size`, -1: not yet grown)."
mutable struct EnvironGrowState
    filled::Int
    size::Int
    EnvironGrowState() = new(0, -1)
end

# PORT: pl-os.c growEnviron
# DIVERGES: the array is a `Vector` and its "memory" a fresh vector of `size` slots (`PL_malloc`, `PL_realloc`): a result that
# is not `e` stands for a moved base pointer; the statics are the argument `st`; `ROUND` is pl-incl.h's. The branch exists
# upstream for systems with neither `setenv` nor `putenv` (pl-os.c:2584-2711); no code of the kernel calls it (the kernel's
# `Setenv` is the `setenv(3)` branch).
"""
    growEnviron(st, e, amount) -> EnvironArray

Grow the environment array `e` by `amount` entries and return the (possibly moved) array; `amount` 0 resets `st` after a dump
(pl-os.c).
"""
function growEnviron(st::EnvironGrowState, e::EnvironArray, amount::Int)::EnvironArray
    if amount == 0                                      # reset after a dump
        st.size = -1
        return e
    end

    if st.size < 0
        n = something(findfirst(isnothing, e), length(e) + 1) - 1   # for(e1=e, filled=0; *e1; e1++, filled++)
        st.filled = n
        st.size = (st.filled + 10 + amount + 31) & ~31  # ROUND(filled+10+amount, 32)
        env = EnvironArray(nothing, st.size)            # PL_malloc(size * sizeof(char *))
        env[1:n] = e[1:n]
        st.filled += amount
        return env
    end

    st.filled += amount
    if st.filled + 1 > st.size
        n = something(findfirst(isnothing, e), length(e) + 1) - 1
        st.size += 32
        env = EnvironArray(nothing, st.size)            # PL_realloc(e, size * sizeof(char *))
        env[1:n] = e[1:n]
        return env
    end

    return e
end

# PORT: pl-os.c setEntry
# DIVERGES: the entry is slot `i` of the array `e` (upstream: the pointer `char **e` to it); no `PL_malloc_atomic`.
"Make slot `i` of the environment array `e` the string `name=value` (pl-os.c)."
function setEntry(e::EnvironArray, i::Int, name::String, value::String)::Nothing
    e[i] = name * "=" * value
    return nothing
end

# PORT: pl-os.c Pause
# DIVERGES: `nanosleep` ended by `EINTR` is a wait on a `Threads.Condition` published as the thread's alert channel
# (`ALERT_LOCK_CV`, as `thread_wait_signal`): `alertThread` (`PL_thread_raise`) notifies it, and a `Timer` does at the
# end of the time; other tasks run meanwhile and the resolution is the millisecond. A signal already pending is handled
# before the first wait; one that `PL_handle_signals` leaves pending does not end the wait again. `ld` is `nothing` for a
# caller without an engine (no signals are handled). `nanosleep` fails with `EINVAL` for a time it cannot represent — a
# NaN, an infinity, or 2^63 seconds and more — and upstream then returns true at once, which is kept; a negative time
# succeeds without waiting.
"""
Suspend execution `t` seconds, running the signals of `ld` that arrive meanwhile; false when one of them raised an
exception, else true (pl-os.c `Pause`).
"""
function Pause(ld::Union{Nothing, PL_local_data}, t::Float64)::Bool
    t < 0.0 && return true
    t < 9.223372036854775807e18 || return true                  # NaN, ±Inf, too big: EINVAL
    if ld === nothing
        sleep(min(t, 1.0e15))
        return true
    end
    gd = _query_gd(ld)
    deadline = time_ns() / 1.0e9 + min(t, 1.0e15)
    held = false                                    # a signal is pending that PL_handle_signals did not take
    while true
        left = deadline - time_ns() / 1.0e9
        left > 0.0 || return true
        cond = Threads.Condition()
        lock(cond)
        try
            PL_LOCK(gd, L_ALERT)
            ld.thread_alert_cond = cond
            ld.thread_alert_type = ALERT_LOCK_CV
            PL_UNLOCK(gd, L_ALERT)
            Threads.atomic_fence()                  # (the type is visible before the mask is read)
            if held || !is_signalled(ld)
                timer = Timer(left) do _
                    lock(cond)
                    try
                        notify(cond)
                    finally
                        unlock(cond)
                    end
                end
                try
                    wait(cond)
                finally
                    close(timer)
                end
            end
        finally
            PL_LOCK(gd, L_ALERT)
            ld.thread_alert_type = 0
            ld.thread_alert_cond = nothing
            PL_UNLOCK(gd, L_ALERT)
            unlock(cond)
        end
        if is_signalled(ld)
            PL_handle_signals(ld) < 0 && return false   # EINTR
        end
        held = is_signalled(ld)
    end
end

# PORT: pl-os.c prog_shell
# DIVERGES: `ld` is an argument; the locale's bytes are returned in a
# `String`. `POSIX_SHELL` is `/bin/sh` (the flag's default, src/os/pl-prologflag.jl).
"The shell `System` runs a command with: the flag `posix_shell`, else `/bin/sh` (pl-os.c)."
function prog_shell(ld::PL_local_data{T})::String where {T}
    a = PL_current_prolog_flag(_query_gd(ld), mk_sym(T, :posix_shell), :atom, ld)
    if a !== nothing
        t = PL_new_term_ref(ld)
        if t != 0 && PL_put_atom(ld, t, a)
            s = PL_get_chars(ld, t, UInt32(CVT_ATOM | REP_MB))
            s === nothing || return String(copy(s))
        end
    end
    return "/bin/sh"                                    # POSIX_SHELL
end

# ORIGINAL: the `dup2()` lines of `System`'s child (pl-os.c:2940-2951), as the descriptors the child is started with.
"The descriptors 0, 1 and 2 of a shell of `ld`: those of its user streams where all three have one, else the process's."
function _shell_stdios(ld::PL_local_data)::Vector{Base.Redirectable}
    fds = (
        _user_fileno(ld, Suser_input(ld)),
        _user_fileno(ld, Suser_output(ld)),
        _user_fileno(ld, Suser_error(ld))
    )
    if all(>=(0), fds)                                          # in >=0 && out >= 0 && err >= 0
        return Base.Redirectable[RawFD(fds[1]), RawFD(fds[2]), RawFD(fds[3])]
    end
    return Base.Redirectable[Base.stdin, Base.stdout, Base.stderr]
end
_user_fileno(ld::PL_local_data, s::Union{Nothing, IOSTREAM})::Int =
    s === nothing ? -1 : Int(_std_fileno(ld, s))

# PORT: pl-os.c System
# (the `__unix__` branch, pl-os.c:2917-3033)
# DIVERGES: `fork`/`execve`/`waitpid` are Julia's process functions (libuv's spawn), with the environment variable `PROLOGCHILD=yes`
# (`Setenv("PROLOGCHILD", "yes")` in the child). Where one of the user streams has no descriptor (`in >= 0 && out >= 0 && err >= 0` fails)
# the child gets `Base.stdin`, `Base.stdout` and `Base.stderr`, the process's 0, 1 and 2. `_spawn_primitive` is the one entry
# that takes the file apart from `argv[0]`. Left out, as code cannot run between libuv's fork and its exec: the hand-over of the controlling
# terminal (`O_ADOPT_CTTY`: `adopt_ctty`, `save_ctty`, `restore_ctty` have no caller) and `PL_cleanup_fork` (an exec ends the
# timers it stops). SIGINT is not ignored and SIGTSTP not reset while waiting: Julia's signal thread owns both. `ERR_SHELL_FAILED` (a
# failed wait) cannot arise. A spawn that fails
# with EAGAIN or ENOMEM is upstream's failed `fork`; any other is the failed `execve` of the child, whose report is written here.
"""
    System(ld, cmd) -> Int

Run `cmd` through the shell and wait for it (pl-os.c): the exit status; a child killed by a signal raises
`shell(signal(Sig), Cmd)` and answers 1.
"""
function System(ld::PL_local_data{T}, cmd::String)::Int where {T}
    shell = prog_shell(ld)
    c = addenv(
        Cmd(String[something(BaseName(shell), shell), "-c", cmd]), "PROLOGCHILD" => "yes"
    )
    file = occursin('/', shell) ? shell : string("./", shell)   # execve() searches no PATH, execvp() does
    p = try
        proc = Base.setup_stdios(_shell_stdios(ld)) do stdios
            Base._spawn_primitive(file, c, stdios)
        end::Base.Process
        wait(proc)                                              # waitpid(pid, &status, 0)
        proc
    catch e
        e isa Base.IOError || rethrow()
        errno = -Int(e.code)
        if errno == Base.Libc.EAGAIN || errno == Base.Libc.ENOMEM   # fork() failed
            PL_error(ld, "shell", 2, MSG_ERRNO, ERR_SYSCALL, "fork", errno)
            return 1
        end
        # the child, where execve() came back: fatalError("Failed to execute %s: %s") ends it by SIGABRT, and only it
        _init_Serror!(
            ld,
            string(
                "[FATAL ERROR: at ", _init_ctime(), "\n\tFailed to execute ", shell,
                ": ",
                OsError(errno), "]\n"
            )
        )
        PL_shell_signalled_error(ld, cmd, 6)
        return 1
    end
    if p.termsignal == 0                                        # WIFEXITED(status)
        return Int(p.exitcode)                                  # WEXITSTATUS(status)
    end
    PL_shell_signalled_error(ld, cmd, Int(p.termsignal))        # WIFSIGNALED(status)
    return 1
end

# ── file names (pl-os.c), since R2 LB2b ──────────────────────────────────────────────────────────
# The file-name functions os/pl-files.c calls, for the Unix branch (`__unix__`, not `O_XOS`, no drives,
# no NetBIOS names, no shares). NOT PORTED, as upstream's other branches: `O_HASDRIVES`, `O_NETBIOS`,
# `O_HASSHARES`, `O_XOS`, `O_CANONICALISE_DIRS`. A file name is a `String` (UTF-8, `REP_FN` in a UTF-8
# locale); `char *` buffers and their `buflen` are not kept (the length checks that remain are against
# `PATH_MAX`), the in-place algorithms run on a copy of the bytes.

# PORT: pl-os.c PrologPath
# DIVERGES: returns the name, or `nothing` where upstream returns NULL with `errno = ENAMETOOLONG` (a name
# of `len` bytes or more); `len` is `PATH_MAX`, upstream's caller passes `sizeof(buf)`.
"The Prolog form of the OS file name `p`: the name itself on Unix; `nothing` when it is `PATH_MAX` bytes or more (pl-os.c)."
PrologPath(p::String)::Union{Nothing, String} = ncodeunits(p) < PATH_MAX ? p : nothing

# PORT: pl-os.c OsPath
# DIVERGES: returns the name (upstream copies it into `buf`).
"The OS form of the Prolog file name `p`: the name itself on Unix (pl-os.c)."
OsPath(p::String)::String = p

# PORT: pl-os.c IsAbsolutePath
"Is `p` an absolute file name: it starts with `/` or is an IRI (pl-os.c)."
IsAbsolutePath(p::String)::Bool = startswith(p, '/') || file_name_is_iri(p) != 0

# PORT: pl-os.c isNetBIOSChar
# DIVERGES: returns a `Bool` (upstream an `int`); `c` is a byte value, 0 is the NUL that ends a C string. Upstream compiles it under
# `O_NETBIOS` (Windows `//host` names) only; its one caller is `skipNetBIOSName`, below (UNAS1), and nothing else calls either here.
"Is the byte `c` allowed in a NetBIOS name: not NUL and none of `\\ / * ? < > | .` (pl-os.c)."
function isNetBIOSChar(c::Int)::Bool
    return c != 0 && !(
        c == Int('\\') || c == Int('/') || c == Int('*') || c == Int('?') ||
        c == Int('<') || c == Int('>') || c == Int('|') || c == Int('.')
    )
end

# PORT: pl-os.c isDriveRelativePath
# DIVERGES: `IS_DIR_SEPARATOR` is the Unix `/` (upstream also takes `\\` under `O_XOS`); the name is a `String`, whose first byte
# upstream reads as `p[0]` (NUL, no separator, for the empty name).
"Does `p` start with a directory separator without being absolute: a name `/...` on a system with drive letters (pl-os.c)."
isDriveRelativePath(p::String)::Bool = startswith(p, '/') && !IsAbsolutePath(p)

# ORIGINAL (LB2b): the byte at 0-based offset `i` of the padded buffer `b`, NUL outside it — what the C code reads
# through `in[1]`, `out[-1]` and `strlen`'s terminator.
_cfn_at(b::Vector{UInt8}, i::Int)::UInt8 = (i >= 0 && i < length(b)) ? b[i + 1] : 0x00

# PORT: pl-os.c skipNetBIOSName
# (swipl-devel 18168e629eab, src/os/pl-os.c:1272-1286)
# DIVERGES: the name is a `String` and the result the 0-based offset of the `/` that ends the NetBIOS name (upstream: the pointer to
# it, so `&s[i]`; the pointer difference to `s` is `i`), or `nothing` for NULL. The bytes are read through `_cfn_at`: NUL outside the
# string, as `s[i]` reads a C string's terminator. Upstream compiles it under `O_NETBIOS` (src/config/wincfg.h:81, Windows only):
# nothing in the kernel calls it (`canonicaliseFileName` has no `O_NETBIOS` branch), so it is tested on its own, on Linux, as pure
# string logic.
"""
    skipNetBIOSName(s) -> Union{Nothing, Int}

If `s` starts with `//` and a NetBIOS name (1 to 16 characters that `isNetBIOSChar` allows) and a `/`, the offset of that `/`; else `nothing` (pl-os.c).
"""
function skipNetBIOSName(s::String)::Union{Nothing, Int}
    b = Vector{UInt8}(codeunits(s))
    slash = UInt8('/')
    if _cfn_at(b, 0) == slash && _cfn_at(b, 1) == slash && isNetBIOSChar(Int(_cfn_at(b, 2)))
        i = 3
        while i < 2 + 16 && isNetBIOSChar(Int(_cfn_at(b, i)))
            i += 1
        end
        i > 2 + 16 && return nothing
        _cfn_at(b, i) == slash && return i
    end

    return nothing
end

# PORT: pl-os.c canonicaliseFileName
# DIVERGES: takes and returns a `String` (upstream edits `path` in place; `buflen` only matters for drives).
# The C pointers `in`, `out`, `start` and the stack `saveb` of `out` positions are 0-based offsets into a
# NUL-padded copy of the bytes.
"""
    canonicaliseFileName(path) -> String

Remove redundant `/`, `./`, `x/../` and the like from `path`, an IRI's scheme and `://` kept (pl-os.c).
"""
function canonicaliseFileName(path::String)::String
    buf = Vector{UInt8}(codeunits(path))
    append!(buf, (0x00, 0x00, 0x00, 0x00))                      # the NUL and the look-ahead past it
    slash = UInt8('/')
    dot = UInt8('.')
    inp = 0
    out = 0
    start = 0
    sl = file_name_is_iri(path)
    if sl != 0
        inp += sl + 3
        out = inp
        start = inp
    end
    while _cfn_at(buf, inp) == slash && _cfn_at(buf, inp + 1) == dot &&
          _cfn_at(buf, inp + 2) == dot && _cfn_at(buf, inp + 3) == slash
        inp += 3
    end
    while _cfn_at(buf, inp) == dot && _cfn_at(buf, inp + 1) == slash
        inp += 2
    end
    if _cfn_at(buf, inp) == slash
        buf[out + 1] = slash
        out += 1
    end
    saveb = Int[out]
    while _cfn_at(buf, inp) != 0x00
        if _cfn_at(buf, inp) == slash
            while true                                          # again:
                _cfn_at(buf, inp) == 0x00 && break
                while _cfn_at(buf, inp + 1) == slash             # delete multiple /
                    inp += 1
                end
                if _cfn_at(buf, inp + 1) == dot
                    if _cfn_at(buf, inp + 2) == slash            # delete /./
                        inp += 2
                        continue
                    end
                    if _cfn_at(buf, inp + 2) == 0x00             # delete trailing /.
                        buf[out + 1] = 0x00
                        return String(buf[1:out])
                    end
                    if _cfn_at(buf, inp + 2) == dot &&
                        (_cfn_at(buf, inp + 3) == slash || _cfn_at(buf, inp + 3) == 0x00)
                        if _cfn_at(buf, out - 1) == dot && _cfn_at(buf, out - 2) == dot &&
                            (out - 2 == start || _cfn_at(buf, out - 3) == slash)
                            for k in 0:2                        # strncpy(out, in, 3)
                                buf[out + k + 1] = buf[inp + k + 1]
                            end
                            inp += 3
                            out += 3
                        else
                            if !isempty(saveb)                  # delete /foo/../
                                out = pop!(saveb)
                                inp += 3
                                if _cfn_at(buf, inp) == 0x00 && out > start + 1
                                    buf[out] = 0x00             # delete trailing /
                                    return String(buf[1:(out - 1)])
                                end
                                continue
                            elseif _cfn_at(buf, start) == slash && out == start + 1
                                inp += 3
                                continue
                            end
                        end
                    end
                end
                break
            end
            _cfn_at(buf, inp) != 0x00 && (inp += 1)
            if out > 0 && _cfn_at(buf, out - 1) != slash
                buf[out + 1] = slash
                out += 1
            end
            push!(saveb, out)
        else
            buf[out + 1] = buf[inp + 1]
            out += 1
            inp += 1
        end
    end
    return String(buf[1:out])
end

# PORT: pl-os.c utf8_path_lwr
# DIVERGES: returns the lower-cased name, or `nothing` where upstream returns NULL with `errno =
# ENAMETOOLONG` (the result would need `PATH_MAX` bytes or more); `makeLowerW` is `_glob_lower` (src/os/pl-glob.jl); only reached when the
# `file_name_case_handling` flag is not `case_sensitive` (the default on Linux is).
"The name `s` with every code point lower-cased, or `nothing` when it gets too long (pl-os.c)."
function utf8_path_lwr(s::String)::Union{Nothing, String}
    out = UInt8[]
    for c in _glob_codes(s)                                     # PL_utf8_code_point(&i, NULL, &c)
        o = length(out)
        _PL__utf8_put_char(out, _glob_lower(c))
        o >= PATH_MAX - 6 && length(out) >= PATH_MAX && return nothing
    end
    return String(out)
end

# The canonical directory cache (pl-os.c `O_CANONICALISE_DIRS`, `GD->os.dir_table`): `canonicalisePath` resolves the symbolic
# links of the DIRECTORY part of a path through it (the last component is kept as written). File-wide DIVERGES:
# (TYPE) the table is `gd.os_dir_table`, a `Vector` of `OS_DIR_TABLE_SIZE` buckets (empty = upstream's `size == 0`), a bucket a
# `Vector{canonical_dir}` newest first, as upstream's chain (`next`) is, so `lookupCanonicalDirFromId` walks the entries in
# upstream's order; the names are `String`s (no `PATH_MAX` buffers: no result is cut at `PATH_MAX` bytes, and the `strcpy`
# in place is a returned `String`); `stat(2)` is Julia's `stat`, whose `.device` and `.inode` are `st_dev` and `st_ino`
# (no `ccall`); a name with a NUL byte is a directory that does not exist (a C string ends at the NUL).
# (THREAD) upstream's table is process-wide and `canonicaliseDir` takes `PL_LOCK(L_OSDIR)`: the table is the database's, and
# the lock is `PL_LOCK(gd, L_OSDIR)` (src/pl-thread.jl), taken in the same place and, as upstream's, only while threads are
# enabled; `initExpand!` reaches the table through `canonicaliseDir` and `cleanupExpand!` runs at shutdown, as upstream's do.
# (MEMORY) `PL_malloc`, `store_string`, `remove_string` and `PL_free` of an entry are the garbage collector's: deleting an entry
# unlinks it, and an entry another reader still holds stays valid until that reader drops it (a second thread, GC).

# PORT: pl-os.c OS_DIR_TABLE_SIZE
"The number of buckets of the canonical directory table, made at the first entry (pl-os.c)."
const OS_DIR_TABLE_SIZE = 32

# (helper, no upstream twin) `stat(2)` of `path`: its device and inode, or `nothing` when the call fails (upstream's `statfunc(OsPath(path, tmp), &buf) == 0`).
function _stat_id(path::String)::Union{Nothing, Tuple{UInt, UInt}}
    '\0' in path && return nothing
    st = try
        stat(OsPath(path))
    catch e
        e isa Base.IOError || rethrow()                         # ENAMETOOLONG and the like: `statfunc(...) != 0`
        return nothing
    end
    return ispath(st) ? (st.device, st.inode) : nothing
end

# PORT: pl-os.c dir_key
# DIVERGES: the bucket's index is 0-based, as upstream's; the caller adds 1 to index a `Vector`; the name's bytes are hashed
# through `MurmurHashAligned2` (src/pl-hash.jl) with `MURMUR_SEED`.
"The bucket (0-based) of the directory `name` in a table of `size` buckets (pl-os.c)."
function dir_key(name::String, size::Int)::Int
    k = MurmurHashAligned2(codeunits(name), ncodeunits(name), MURMUR_SEED)
    return Int(k & UInt32(size - 1))
end

# PORT: pl-os.c lookupCanonicalDir
# DIVERGES: the database is an argument; the result is `nothing` where upstream returns NULL. The four functions on the table take no
# lock, as upstream's: their caller `canonicaliseDir` holds `L_OSDIR`. (`PL_cwd` holds `L_OS` when it gets here: `L_OS` comes first.)
"The entry of the directory `name` in the canonical directory table, or `nothing` (pl-os.c)."
function lookupCanonicalDir(gd::PL_global_data, name::String)::Union{Nothing, canonical_dir}
    tab = gd.os_dir_table
    if !isempty(tab)
        for cd in tab[dir_key(name, length(tab)) + 1]
            cd.name == name && return cd
        end
    end
    return nothing
end

# PORT: pl-os.c lookupCanonicalDirFromId
# DIVERGES: the database is an argument; the stat result is its `device` and `inode`; `nothing` where upstream returns NULL.
"The first entry, buckets in order and newest first, with this device and inode, or `nothing` (pl-os.c)."
function lookupCanonicalDirFromId(
    gd::PL_global_data, device::UInt, inode::UInt
)::Union{Nothing, canonical_dir}
    for bucket in gd.os_dir_table
        for dn in bucket
            dn.inode == inode && dn.device == device && return dn
        end
    end
    return nothing
end

# PORT: pl-os.c createCanonicalDir
# DIVERGES: the database is an argument; the stat result is its `device` and `inode`; the entry is made at the head of its bucket.
"Make the entry `name` -> `canonical` with this device and inode, creating the table at the first entry (pl-os.c)."
function createCanonicalDir(
    gd::PL_global_data, name::String, canonical::String, device::UInt, inode::UInt
)::canonical_dir
    tab = gd.os_dir_table
    if isempty(tab)
        for _ in 1:OS_DIR_TABLE_SIZE
            push!(tab, canonical_dir[])
        end
    end
    cd = canonical_dir(name, canonical, device, inode)
    pushfirst!(tab[dir_key(name, length(tab)) + 1], cd)
    return cd
end

# PORT: pl-os.c deleteCanonicalDir
# DIVERGES: the database is an argument; no strings to free (MEMORY, see above); upstream's `assert(cd)` (the entry is in its
# chain) is an `@assert`.
"Unlink the entry `d` from the canonical directory table (pl-os.c)."
function deleteCanonicalDir(gd::PL_global_data, d::canonical_dir)::Nothing
    tab = gd.os_dir_table
    bucket = tab[dir_key(d.name, length(tab)) + 1]
    i = findfirst(x -> x === d, bucket)
    @assert i !== nothing "deleteCanonicalDir: the entry is not in its bucket"
    deleteat!(bucket, i)
    return nothing
end

# PORT: pl-os.c cleanupExpand
# DIVERGES: the database is an argument; the entries are the garbage collector's (MEMORY, see above), so the table is emptied
# (`size = 0`); `PL_changed_cwd()` is its body on the database, `paths_CWDdir = ""`.
"Empty the canonical directory table and forget the cached working directory (pl-os.c)."
function cleanupExpand!(gd::PL_global_data)::Nothing
    empty!(gd.os_dir_table)
    gd.paths_CWDdir = ""                                        # PL_changed_cwd()
    return nothing
end

# PORT: pl-os.c verify_entry
# DIVERGES: the database is an argument; `OsPath` is the name itself; the debug messages are not kept.
"""
    verify_entry(gd, d) -> Bool

Is the cache entry `d` still safe? When its directory has another inode or device the entry is updated (and `true`); when
it no longer exists the entry is deleted and the answer is `false` (pl-os.c).
"""
function verify_entry(gd::PL_global_data, d::canonical_dir)::Bool
    id = _stat_id(d.canonical)
    if id !== nothing
        if d.inode == id[2] && d.device == id[1]
            return true
        end
        d.inode = id[2]                                         # inode/device altered
        d.device = id[1]
        return true
    end
    deleteCanonicalDir(gd, d)                                   # no longer exists
    return false
end

# PORT: pl-os.c canonicaliseDir_sync
# DIVERGES: returns the canonical name (upstream rewrites `path` in place); the database is an argument; the debug messages are
# not kept. `e` is the 0-based offset of upstream's pointer into the bytes of `path`.
"""
    canonicaliseDir_sync(gd, path) -> String

The name of the directory `path` with the symbolic links of its parent directories resolved, remembered in the table (pl-os.c);
a directory that does not exist is returned as written. The caller holds `L_OSDIR`.
"""
function canonicaliseDir_sync(gd::PL_global_data, path::String)::String
    d = lookupCanonicalDir(gd, path)
    if d !== nothing && verify_entry(gd, d)
        return d.name != d.canonical ? d.canonical : path
    end
    id = _stat_id(path)
    if id !== nothing
        d = lookupCanonicalDirFromId(gd, id[1], id[2])
        if d !== nothing && verify_entry(gd, d)
            return d.canonical                                  # found by id
        end
        b = codeunits(path)
        e = length(b) - 1
        while b[e + 1] != UInt8('/') && e > 1
            e -= 1
        end
        if e > 0
            parent = canonicaliseDir_sync(gd, String(b[1:e]))
            parent = parent * String(b[(e + 1):end])
            createCanonicalDir(gd, path, parent, id[1], id[2])
            return parent
        else
            createCanonicalDir(gd, path, path, id[1], id[2])
            return path
        end
    end
    return path                                                 # nonexisting
end

# PORT: pl-os.c canonicaliseDir
# DIVERGES: returns the canonical name (upstream rewrites `path` in place and returns it); the database is an argument.
"`canonicaliseDir_sync` under `PL_LOCK(L_OSDIR)` (pl-os.c)."
function canonicaliseDir(gd::PL_global_data, path::String)::String
    PL_LOCK(gd, L_OSDIR)
    try
        return canonicaliseDir_sync(gd, path)
    finally
        PL_UNLOCK(gd, L_OSDIR)
    end
end

# PORT: pl-os.c initExpand
# DIVERGES: the database is an argument; the names `canonicaliseDir` rewrote in place are not used by upstream either.
# `Getenv` is `getenv3`. An empty element of `CANONICAL_PATHS` is canonicalised too (the empty name does not exist), a
# trailing `:` ends the loop, as upstream's `while(*cpaths)`.
"Start the working-directory cache and warm the canonical directory table with `CANONICAL_PATHS`, `HOME`, `PWD` and `CWD` (pl-os.c)."
function initExpand!(gd::PL_global_data)::Nothing
    gd.paths_CWDdir = ""
    cpaths = getenv3("CANONICAL_PATHS")
    if cpaths !== nothing
        b = codeunits(cpaths)
        i = 1
        while i <= length(b)
            e = findnext(==(UInt8(':')), b, i)
            if e !== nothing
                canonicaliseDir(gd, String(b[i:(e - 1)]))
                i = e + 1
            else
                canonicaliseDir(gd, String(b[i:end]))
                break
            end
        end
    end
    for var in ("HOME", "PWD", "CWD")
        dir = getenv3(var)
        dir === nothing || canonicaliseDir(gd, dir)
    end
    return nothing
end

# PORT: pl-os.c canonicalisePath
# DIVERGES: `ld` is an argument and the result is a `String`, or `nothing` after raising
# `representation_error(max_path_length)`; NOT PORTED: the `O_XOS` case-preserving branch; with no database (`ld.GD` is
# `nothing`, no query opened) there is no cache and the directory part is not resolved; the result is not cut at `PATH_MAX`.
"""
    canonicalisePath(ld, path) -> String or nothing

`canonicaliseFileName`, then lower-cased unless the `file_name_case_handling` flag says the file system is
case-sensitive, then the symbolic links of the directory part resolved through `canonicaliseDir` (pl-os.c).
"""
function canonicalisePath(
    ld::PL_local_data{T}, path::String
)::Union{Nothing, String} where {T}
    p = canonicaliseFileName(path)
    if !truePrologFlag(ld, PLFLAG_FILE_CASE)                    # not case-sensitive
        p = utf8_path_lwr(p)
        if p === nothing
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            return nothing
        end
    end
    gd = ld.GD
    if gd !== nothing && !isempty(p)                            # O_CANONICALISE_DIRS
        bytes = codeunits(p)
        e = length(bytes) - 1
        while bytes[e + 1] != UInt8('/') && e > 0
            e -= 1
        end
        dirname = canonicaliseDir(gd, String(bytes[1:e]))
        p = dirname * String(bytes[(e + 1):end])
    end
    return p
end

# PORT: pl-os.c BaseName
# DIVERGES: returns the name, or `nothing` where upstream returns NULL with `errno = ENAMETOOLONG`.
"""
    BaseName(f) -> String or nothing

The last component of `f`, trailing `/` ignored; `/` for `/` and `""` for `""` (pl-os.c).
"""
function BaseName(f::String)::Union{Nothing, String}
    b = codeunits(f)
    e = length(b)
    e == 0 && return ""
    while e > 0 && b[e] == UInt8('/')
        e -= 1
    end
    stop = e
    while e > 0 && b[e] != UInt8('/')
        e -= 1
    end
    # C: `e == end && *e == '/'`: only slashes (0-based `*e` is `b[e + 1]`)
    stop == e && b[e + 1] == UInt8('/') && return "/"
    stop - e + 1 <= PATH_MAX || return nothing
    return String(b[(e + 1):stop])
end

# PORT: pl-os.c DirName
# DIVERGES: returns the name, or `nothing` where upstream returns NULL with `errno = ENAMETOOLONG`; the
# in-place case (`dir == f`) is not kept.
"""
    DirName(f) -> String or nothing

The directory part of `f`: `.` when it has none, `/` for a name at the root, trailing `/` ignored (pl-os.c).
"""
function DirName(f::String)::Union{Nothing, String}
    b = codeunits(f)
    e = length(b)
    e == 0 && return "."
    while e > 0 && b[e] == UInt8('/')
        e -= 1
    end
    while e > 0 && b[e] != UInt8('/')
        e -= 1
    end
    while e > 0 && b[e] == UInt8('/')
        e -= 1
    end
    e == 0 && return b[1] == UInt8('/') ? "/" : "."
    e + 1 <= PATH_MAX || return nothing
    return String(b[1:e])
end

# PORT: pl-os.c takeWord
# DIVERGES: reads the bytes `b` from index `i` and returns the word and the index after it, or `nothing`
# after raising `representation_error(max_variable_length)`; `maxlen` is `PATH_MAX`, as `sizeof(wordbuf)`.
function takeWord(
    ld::PL_local_data{T}, b::AbstractVector{UInt8}, i::Int
)::Union{Nothing, Tuple{String, Int}} where {T}
    start = i
    left = PATH_MAX - 1
    while i <= length(b) && (isAlpha(Int(b[i])) || b[i] == UInt8('_'))
        left -= 1
        if left < 0
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_variable_length))
            return nothing
        end
        i += 1
    end
    return (String(b[start:(i - 1)]), i)
end

# ORIGINAL: the byte offset of `pw_dir` in `struct passwd`, known only where the layout is read off the platform's
# <pwd.h> (Julia's Base.Libc has no passwd struct), `nothing` elsewhere, never a guessed offset.
# Linux, glibc `pwd/pwd.h` (musl's `include/pwd.h` declares the same fields): pw_name, pw_passwd, pw_uid, pw_gid,
#   pw_gecos, pw_dir, pw_shell, the ids 4 bytes: 64-bit 0, 8, 16, 20, 24, 32; 32-bit 0, 4, 8, 12, 16, 20.
# macOS 64-bit, Apple Libc `include/pwd.h`: pw_name, pw_passwd, pw_uid, pw_gid, pw_change (`__darwin_time_t`,
#   8 bytes), pw_class, pw_gecos, pw_dir, pw_shell, pw_expire: 0, 8, 16, 20, 24, 32, 40, 48.
function _passwd_dir_offset(
    islinux::Bool, isapple::Bool, wordsize::Int
)::Union{Nothing, Int}
    islinux && wordsize == 64 && return 32
    islinux && wordsize == 32 && return 20
    isapple && wordsize == 64 && return 48
    return nothing
end

# The `~fred` branch of expandVars (marker below): `getpwnam(user)`, then `pwent->pw_dir`, pl-os.c:1582-1598.
# Differences (covered by expandVars' DIVERGES below): the directory is copied into a `String` at once and the GD->os.fred/fredshome cache is not kept; `off` is `pw_dir`'s offset from
# `_passwd_dir_offset`. The caller passes a word of letters and `_` (takeWord), so the Cstring conversion cannot meet a NUL.
# `nothing` is the C's "no such user" (a NULL pointer, checked before any read).
function _getpwnam_dir(user::String, off::Int)::Union{Nothing, String}
    p = ccall((:getpwnam, LIBC), Ptr{Cvoid}, (Cstring,), user)
    p == C_NULL && return nothing
    d = unsafe_load(Ptr{Ptr{UInt8}}(p + off))                   # pwent->pw_dir
    return unsafe_string(d)                                     # NUL-terminated (libc contract), a non-NULL result's
end

# ORIGINAL (S13DIVFLAG3): the two branches of expandVars that upstream runs under `PL_LOCK(L_OS)`: the home of the user, asked once
# (`GD->os.myhome`), and that of another user, the last one kept (`GD->os.fred`, `GD->os.fredshome`: one pair here). An engine without a
# database keeps nothing.
"The directory `~` stands for: `HOME` when it was first asked for, else `/`."
function _my_home(gd::Union{Nothing, PL_global_data})::String
    gd === nothing || PL_LOCK(gd, L_OS)
    try
        value = gd === nothing ? nothing : gd.os_myhome
        if value === nothing
            home = Getenv("HOME")
            value = (home !== nothing && PrologPath(home) !== nothing) ? home : "/"
            gd === nothing || (gd.os_myhome = value)
        end
        return value
    finally
        gd === nothing || PL_UNLOCK(gd, L_OS)
    end
end

"The home directory of `user` (`off`: see `_getpwnam_dir`), or `nothing` when there is no such user."
function _user_home(
    gd::Union{Nothing, PL_global_data}, user::String, off::Int
)::Union{Nothing, String}
    gd === nothing || PL_LOCK(gd, L_OS)
    try
        fred = gd === nothing ? nothing : gd.os_fred
        fred !== nothing && fred[1] == user && return fred[2]
        dir = _getpwnam_dir(user, off)
        gd === nothing || dir === nothing || (gd.os_fred = (user, dir))
        return dir
    finally
        gd === nothing || PL_UNLOCK(gd, L_OS)
    end
end

# PORT: pl-os.c expandVars
# DIVERGES: `ld` is an argument and the result a `String`, or `nothing` after raising the error; the errors are raised after
# `L_OS` is released; `~user` reads pw_dir at a byte offset
# of `struct passwd` that is known on Linux and on 64-bit macOS (`_passwd_dir_offset`), and is refused by name
# (NotPortedError) on any other platform; a user that does not exist raises `existence_error(user, Name)` when `fileerrors` is set.
"""
    expandVars(ld, pattern) -> String or nothing

Expand `~` (the home directory) at the start of `pattern` and every `\$name` in it (pl-os.c): an unset variable
raises `existence_error(variable, Name)` when the `fileerrors` flag is set; an expansion of `PATH_MAX` bytes or more
raises `representation_error(max_path_length)`.
"""
function expandVars(ld::PL_local_data{T}, pattern::String)::Union{Nothing, String} where {T}
    maxlen = PATH_MAX
    size = 0
    out = IOBuffer()
    b = codeunits(pattern)
    n = length(b)
    i = 1
    if n >= 1 && b[1] == UInt8('~')
        i = 2
        w = takeWord(ld, b, i)
        w === nothing && return nothing
        user, i = w
        if isempty(user)                                        # ~/bla
            value = _my_home(ld.GD)
        else                                                    # ~fred
            off = _passwd_dir_offset(Sys.islinux(), Sys.isapple(), Sys.WORD_SIZE)
            # KEPT (S13REFUS2): the layout of `struct passwd` is known for Linux and macOS only
            off === nothing &&
                throw(
                    NotPortedError{T}(
                        mk_sym(T, :user),
                        "expandVars: ~user (getpwnam) off Linux and macOS",
                        "R2"
                    )
                )
            dir = _user_home(ld.GD, user, off)
            if dir === nothing                                  # !(pwent = getpwnam(user))
                if truePrologFlag(ld, PLFLAG_FILEERRORS)
                    name = PL_new_term_ref(ld)
                    PL_put_atom(ld, name, mk_sym(T, _sym_of_text(String(user))))
                    PL_error(ld, ERR_EXISTENCE, mk_sym(T, :user), name)
                end
                return nothing
            end
            value = dir
        end
        size += ncodeunits(value)
        if size + 1 >= maxlen
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            return nothing
        end
        write(out, value)
        # ~/ should not become //
        !isempty(value) && value[end] == '/' && i <= n && b[i] == UInt8('/') && (i += 1)
    end
    while i <= n
        c = b[i]
        i += 1
        if c == UInt8('$')
            w = takeWord(ld, b, i)
            w === nothing && return nothing
            var, i2 = w
            if !isempty(var)
                i = i2
                value = Getenv(var)                             # NULL too when it does not fit PATH_MAX bytes
                if value === nothing
                    if truePrologFlag(ld, PLFLAG_FILEERRORS)
                        name = PL_new_term_ref(ld)
                        PL_put_atom(ld, name, mk_sym(T, _sym_of_text(String(var))))
                        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :variable), name)
                    end
                    return nothing
                end
                size += ncodeunits(value)
                if size + 1 >= maxlen
                    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
                    return nothing
                end
                write(out, value)
                continue
            end
        end
        size += 1                                               # def:
        if size + 1 >= maxlen
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            return nothing
        end
        write(out, c)
    end
    size += 1
    if size >= maxlen
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return nothing
    end
    return String(take!(out))
end

# PORT: pl-os.c AbsoluteFile
# DIVERGES: `ld` is an argument and the result a `String`, or `nothing`; NOT PORTED: the drive-relative branch.
"""
    AbsoluteFile(ld, spec) -> String or nothing

The canonical absolute name of the file `spec`: variables expanded under the `file_name_variables` flag, a
relative name taken from the working directory (pl-os.c).
"""
function AbsoluteFile(ld::PL_local_data{T}, spec::String)::Union{Nothing, String} where {T}
    file = PrologPath(spec)
    file === nothing && return nothing
    if truePrologFlag(ld, PLFLAG_FILEVARS)
        file = expandVars(ld, file)
        file === nothing && return nothing
    end
    IsAbsolutePath(file) && return canonicalisePath(ld, file)
    cwd = PL_cwd(ld)
    cwd === nothing && return nothing
    if ncodeunits(cwd) + ncodeunits(file) + 1 >= PATH_MAX
        PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        return nothing
    end
    return canonicalisePath(ld, cwd * file)
end

# PORT: pl-os.c PL_changed_cwd
"Forget the cached working directory (pl-os.c); the next `PL_cwd` asks the OS."
function PL_changed_cwd(ld::PL_local_data)::Nothing
    gd = ld.GD
    gd === nothing && return nothing
    PL_LOCK(gd, L_OS)
    gd.paths_CWDdir = ""
    PL_UNLOCK(gd, L_OS)
    return nothing
end

# PORT: pl-os.c cwd_unlocked
# DIVERGES: returns the directory (with its closing `/`), or `nothing` after raising the error (upstream fills a caller's
# buffer `cwd` of `cwdlen` bytes: the length test at the end is against PATH_MAX); with no database
# (`ld.GD`, set by `PL_open_query`) there is no cache and the OS is asked every time. `pwd()` is `getcwd(3)`
# through libuv, whose failure carries the `errno`.
"""
    cwd_unlocked(ld) -> String or nothing

The current working directory, canonical and ending in `/`, cached in `GD->paths.CWDdir` (pl-os.c; the body of `PL_cwd`).
"""
function cwd_unlocked(ld::PL_local_data{T})::Union{Nothing, String} where {T}
    gd = ld.GD
    cwd = gd === nothing ? "" : gd.paths_CWDdir
    if isempty(cwd)
        buf = try
            pwd()
        catch e
            e isa Base.IOError || rethrow()
            tmp = PL_new_term_ref(ld)
            PL_put_atom(ld, tmp, mk_sym(T, Symbol(".")))
            PL_error(
                ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :getcwd),
                mk_sym(T, :directory), tmp, -Int(e.code)
            )
            return nothing
        end
        buf = canonicalisePath(ld, buf)
        if buf === nothing
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            return nothing
        end
        cwd = buf * "/"
        gd === nothing || (gd.paths_CWDdir = cwd)
    end
    if ncodeunits(cwd) < PATH_MAX
        return cwd
    end
    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
    return nothing
end

# PORT: pl-os.c PL_cwd
# DIVERGES: the result is a `String`, not a caller's buffer; without a database there is no cache and no lock.
"The current working directory, canonical and ending in `/`, or `nothing` after raising the error (pl-os.c)."
function PL_cwd(ld::PL_local_data)::Union{Nothing, String}
    gd = ld.GD
    gd === nothing && return cwd_unlocked(ld)
    PL_LOCK(gd, L_OS)
    try
        return cwd_unlocked(ld)
    finally
        PL_UNLOCK(gd, L_OS)
    end
end

# PORT: pl-os.c is_cwd
"Is `dir` the cached working directory (pl-os.c)?"
function is_cwd(ld::PL_local_data, dir::String)::Bool
    gd = ld.GD
    gd === nothing && return false
    PL_LOCK(gd, L_OS)
    rc = !isempty(gd.paths_CWDdir) && dir == gd.paths_CWDdir
    PL_UNLOCK(gd, L_OS)
    return rc
end

# PORT: pl-os.c ChDir
# DIVERGES: returns 0 on success and else the `errno` of the failed `chdir(2)` (upstream: a Bool, `errno` read by
# the caller), or -1 when `AbsoluteFile` failed (its error is raised); `cd` is libuv's `uv_chdir`.
"Change the working directory to `path`: 0, or the `errno` of the failure (pl-os.c)."
function ChDir(ld::PL_local_data, path::String)::Int
    ospath = OsPath(path)
    (isempty(path) || path == "." || is_cwd(ld, path)) && return 0
    tmp = AbsoluteFile(ld, path)
    tmp === nothing && return -1
    is_cwd(ld, tmp) && return 0
    try
        cd(ospath)
    catch e
        e isa Base.IOError || rethrow()
        return -Int(e.code)
    end
    endswith(tmp, '/') || (tmp *= "/")
    gd = ld.GD
    if gd !== nothing
        PL_LOCK(gd, L_OS)                                       # Lock with PL_changed_cwd() and PL_cwd()
        gd.paths_CWDdir = tmp
        PL_UNLOCK(gd, L_OS)
    end
    return 0
end

# PORT: pl-os.h TTY_COOKED
"The initial terminal mode: echo (pl-os.h)."
const TTY_COOKED = 1
# PORT: pl-os.h TTY_RAW
"The terminal mode without echo, non-blocking (pl-os.h)."
const TTY_RAW = 2
# PORT: pl-os.h TTY_SAVE
"The terminal mode argument that only saves the status (pl-os.h)."
const TTY_SAVE = 3

# PORT: pl-os.c Sttymode
# (swipl-devel cbf4e189, src/os/pl-os.c:2149-2152)
"The terminal mode of the stream `s`: `TTY_RAW` when it carries `SIO_RAW`, else `TTY_COOKED` (pl-os.c)."
Sttymode(s::IOSTREAM)::Int = (s.flags & SIO_RAW) != 0 ? TTY_RAW : TTY_COOKED

# PORT: pl-os.c Sset_ttymode
# (swipl-devel cbf4e189, src/os/pl-os.c:2154-2160)
"Record the terminal mode `mode` in the stream `s`: `SIO_RAW` for `TTY_RAW`, else cleared (pl-os.c)."
function Sset_ttymode(s::IOSTREAM, mode::Int)::Nothing
    if mode == TTY_RAW
        s.flags |= SIO_RAW
    else
        s.flags &= ~SIO_RAW
    end

    return nothing
end

# PORT: pl-os.c Sread_terminal
# DIVERGES: the read function of the terminal streams (`ResetTty` installs it; `S_read` reaches it through `Sread_user`'s
# entry, src/os/pl-file.jl): the stream `s` is what upstream's `handle`
# identifies (`Sinput->handle == handle` is `isSinput(s)`), the original read `GD->os.org_terminal.read` is the stream's own
# function set (`S_read_wrapped`), the output stream tested for a tty and flushed is `user_output` (`Soutput` and
# `Suser_output` are one object upstream), `LD->read_source` is saved and restored as a copy.
"""
    Sread_terminal(gd, ld, s, mem, from, size) -> Int

Read at most `size` bytes of the terminal stream `s` into `mem` at `from`: prompt first when `s` is the standard input
(pl-os.c), dispatch events, read through the stream's own function set, map end-of-file and a final newline on the prompt
state. The count, 0 at end of file, -1 on error.
"""
function Sread_terminal(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, mem::Vector{UInt8}, from::Int,
    size::Int
)::Int where {T}
    rs = ld.read_source
    oldpos = rs.position
    oldsrc = source_location{T}(                        # source_location oldsrc = LD->read_source
        rs.file,
        IOPOS(
            oldpos.byteno, oldpos.charno, oldpos.lineno, oldpos.linepos, oldpos.esc_state
        )
    )
    uo = Suser_output(ld)

    if isSinput(s)                                      # Sinput->handle == handle
        if ld.prompt_next && (s.flags & SIO_RAW) == 0 && (s.flags & SIO_ISATTY) != 0
            PL_write_prompt(gd, ld, true)
        elseif uo !== nothing && (uo.flags & SIO_ISATTY) != 0
            Sflush(uo)
        end

        if !PL_dispatch(gd, ld, s, PL_DISPATCH_WAIT)    # a signal or an event callback raised an exception
            Sset_exception(ld, s, PL_exception(ld, 0))
            ld.read_source = oldsrc
            return -1
        end
        rc = S_read_wrapped(s, mem, from, size)         # (*GD->os.org_terminal.read)(handle, buf, size)

        if rc == 0                                      # end-of-file
            ui = Suser_input(ld)
            if s === ui
                Sclearerr(s, ld)
                ld.prompt_next = true
            end
        elseif rc > 0 && mem[from + rc - 1] == UInt8('\n')
            ld.prompt_next = true
        end

        ld.read_source = oldsrc
    else
        rc = S_read_wrapped(s, mem, from, size)
    end

    return rc
end

# ── the temporary-file registry (pl-os.c: TemporaryFile, DeleteTemporaryFile, RemoveTemporaryFiles), W12-TMPFILES ──
# Ported here (each has its own PORT marker below): TemporaryFile, tmp_dir, verify_tmp_dir, free_tmp_name, DeleteTemporaryFile, RemoveTemporaryFiles
# (swipl-devel 18168e62, src/os/pl-os.c:585-846; the pin). Callers: tmp_file/2 and `$tmp_file_stream`/4 (src/os/pl-files.jl),
# delete_file/1 (`DeleteTemporaryFile`) and the halt (`PL_cleanup`: `RemoveTemporaryFiles`, src/pl-init.jl).
# DIVERGES (representation, W12-TMPFILES): `GD->os.tmp_files`, upstream's table of the atoms handed out, is
# `gd.os_tmp_files::Set{String}`, keyed by the file name's text (an atom's identity is its text); the order the halt
# removes the names in is the set's, as upstream's table order is unspecified. `static int temp_counter` is
# `gd.os_temp_counter` (one counter per database: upstream's is one per process; the kernel allows no module-level
# mutable state, tools/lint_globals.jl: two databases of one process can hand out the same `tmp_file/2` name, a file
# made by `$tmp_file_stream/4` retries on EEXIST as upstream). Names and file descriptors are Julia values: a failure
# is the `errno` (an `Int`) where upstream returns NULL_ATOM and leaves `errno`; the descriptor of a created file is
# the `Base.Filesystem.File` that `open(2)` made, which `$tmp_file_stream`/4 hands to `Sfdopen`. The Windows branch
# (`O_XOS`, `_wtempnam`) stays unwritten (Linux kernel). `ATOMIC_INC(&temp_counter)` is `@atomic`. DIVERGES: upstream adds to and
# deletes from its table without a lock (the table is safe for that); a `Set` is not, so both take `L_OS`.

# ORIGINAL (W12-TMPFILES): Linux's EEXIST (errno.h), as src/pl-error.jl's constants.
const EEXIST = 17

# PORT: pl-os.c SWIPL_TMP_DIR
"The directory temporary files are made in when the flag `tmp_dir` holds no text atom (pl-os.c)."
const SWIPL_TMP_DIR = "/tmp"

# PORT: pl-os.c tmp_dir
# DIVERGES: no cache of the flag's atom and its converted text (`tmp_aname`, `tmp_name`, `clean_tmp_dir`): the text of
# the atom is the `String` itself.
"The directory for temporary files: the atom of the flag `tmp_dir`, else `SWIPL_TMP_DIR` (pl-os.c)."
function tmp_dir(ld::PL_local_data{T})::String where {T}
    a = current_prolog_flag_atom(_query_gd(ld), mk_sym(T, :tmp_dir), ld)
    (a === nothing || kind(a) !== SYM || is_reserved_symbol(a) || is_blob(a)) &&
        return SWIPL_TMP_DIR
    return sym_text(a)
end

# PORT: pl-os.c verify_tmp_dir
"Is `tmpdir` an existing directory; if not, print the warning `invalid_tmp_dir(Dir, Reason)` and answer false (pl-os.c)."
function verify_tmp_dir(ld::PL_local_data{T}, tmpdir::String)::Bool where {T}
    ExistsDirectory(_os_file_name(tmpdir)) && return true
    msg = _message_term(
        ld, :invalid_tmp_dir, _err_atom(ld, mk_sym(T, _sym_of_text(String(tmpdir)))),
        _err_atom(ld, mk_sym(T, Symbol("no such directory")))
    )
    printMessage(ld, :warning, msg)                 # (to prevent ignoring return value warning)
    return false
end

# ORIGINAL: `name` as `PL_mb_text(&txt, REP_FN)` leaves it: the locale's bytes, or the text as it was where the locale cannot hold it.
"The bytes the system knows the file `name` by, as a `String`."
_os_file_name(name::String)::String = something(_fn_string(name), name)

# PORT: pl-os.c TemporaryFile
# DIVERGES: see the section's comment: the result is `(name, file)` — `file` the `Base.Filesystem.File` opened
# with O_CREAT|O_EXCL|O_WRONLY, mode 0600, when `with_file` (upstream's `fdp != NULL`), else `nothing` — or the errno
# that upstream leaves where it returns NULL_ATOM (`ENAMETOOLONG` for a name of PATH_MAX bytes or more; `ENOENT` after
# the warning of an invalid `tmp_dir`). DIVERGES: upstream reads whatever errno the warning's printing leaves (swipl 10.1.20 answers
# 'No such file or directory' in one run and 'Invalid argument' in another, for the same flag); both give `existence_error(
# temporary_file, Base)` and only the context's text differs, so `ENOENT` it is.
"""
    TemporaryFile(ld, id, ext, with_file) -> (name, file) or errno

Make the name of a unique temporary file `<tmp_dir>/swipl_<id>_<pid>_<n>.<ext>` (the result has it as `REP_FN` bytes) and enter it in the registry the halt
and delete_file/1 read; with `with_file`, also create the file (pl-os.c).
"""
function TemporaryFile(
    ld::PL_local_data{T}, id::String, ext::String, with_file::Bool
)::Union{Tuple{String, Union{Nothing, Base.Filesystem.File}}, Int} where {T}
    gd = _query_gd(ld)
    tmpdir = tmp_dir(ld)
    verify_tmp_dir(ld, tmpdir) || return ENOENT
    while true
        tmpid = @atomic gd.os_temp_counter += 1     # ATOMIC_INC(&temp_counter)
        sep = isempty(id) ? "" : "_"
        esep = isempty(ext) ? "" : "."
        temp = string(tmpdir, "/swipl_", id, sep, Libc.getpid(), "_", tmpid, esep, ext)
        ncodeunits(temp) >= PATH_MAX && return Int(ENAMETOOLONG)
        file = nothing
        if with_file
            file = try
                Base.Filesystem.open(
                    _os_file_name(temp),
                    Base.Filesystem.JL_O_CREAT | Base.Filesystem.JL_O_EXCL |
                    Base.Filesystem.JL_O_WRONLY,
                    0o600
                )
            catch e
                e isa Base.IOError || rethrow()
                -e.code == EEXIST && continue       # goto retry
                return Int(-e.code)
            end
        end
        PL_LOCK(gd, L_OS)
        try
            push!(gd.os_tmp_files, temp)            # addNewHTable(GD->os.tmp_files, tname, true)
        finally
            PL_UNLOCK(gd, L_OS)
        end
        return (_os_file_name(temp), file)
    end
end

# PORT: pl-os.c free_tmp_name
# DIVERGES: the name is a `String` (no atom to unregister); the result is whether the file was removed.
"Remove the file `name` of the registry (pl-os.c)."
free_tmp_name(name::String)::Bool = RemoveFile(_os_file_name(name)) == 0

# PORT: pl-os.c free_tmp_symbol
# (the registry `gd.os_tmp_files` is a set of names; the value upstream's table holds, `true`, is not read)
"The destructor of an entry of the registry of temporary files: remove the file (pl-os.c)."
function free_tmp_symbol(name::String)::Nothing
    free_tmp_name(name)
    return nothing
end

# PORT: pl-os.c DeleteTemporaryFile
# DIVERGES: `name` is the atom's text; the database is an argument.
"Delete `name` if it is a temporary file of the registry and forget it; false if it is none or the deletion failed (pl-os.c)."
function DeleteTemporaryFile(gd::PL_global_data, name::String)::Bool
    PL_LOCK(gd, L_OS)                               # deleteHTable(GD->os.tmp_files, name)
    found = try
        name in gd.os_tmp_files && (delete!(gd.os_tmp_files, name); true)
    finally
        PL_UNLOCK(gd, L_OS)
    end
    return found && free_tmp_name(name)
end

# PORT: pl-os.c RemoveTemporaryFiles
# DIVERGES: the database is an argument.
"Remove every file of the registry (a name of a file that was never created, or already deleted, is skipped) and empty it (pl-os.c)."
function RemoveTemporaryFiles(gd::PL_global_data)::Nothing
    PL_LOCK(gd, L_OS)
    t = try
        taken = copy(gd.os_tmp_files)               # t = GD->os.tmp_files; GD->os.tmp_files = NULL
        empty!(gd.os_tmp_files)
        taken
    finally
        PL_UNLOCK(gd, L_OS)
    end
    for name in t                                   # destroyHTable(t), outside the lock
        free_tmp_name(name)
    end
    return nothing
end

# ----- INIT12: the rest of the leaf functions of pl-os.c: OS errors, the clock jitter, the CPU count and the memory, the program search,
# `initOs` and `cleanupOs` (swipl-devel 18168e629eab, src/os/pl-os.c) -----

# PORT: pl-os.c clock_jitter
# (src/os/pl-os.c:224-240, the O_MITIGATE_SPECTRE branch: pl-incl.h:204 defines it)
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"""
    clock_jitter(ld, t) -> Float64

`t` seconds cut to 20 microseconds (`modf(t*50000, &i)`, `i/50000`) when the flag `mitigate_spectre` is on, else `t` (pl-os.c).
"""
function clock_jitter(ld::PL_local_data, t::Float64)::Float64
    if truePrologFlag(ld, PLFLAG_MITIGATE_SPECTRE)
        i = trunc(t * 50000.0)                  # modf(t*50000.0, &i): the integral part, toward zero
        t = i / 50000.0
    end
    return t
end

# PORT: pl-os.c matchName
# DIVERGES: returns the value as a `String` (upstream a pointer into `e`), or `nothing` for NULL; upstream compiles it in the
# no-`putenv` branch (an own `environ` array), which this port does not use: `Setenv` calls `setenv(3)`.
"""
    matchName(e, name) -> Union{Nothing, String}

`e` is an environment entry `NAME=value` (or just `NAME`): the text after the `=` (empty when `e` ends after the name) if its name is
exactly `name`, else `nothing` (pl-os.c).
"""
function matchName(e::String, name::String)::Union{Nothing, String}
    eb = codeunits(e)
    nb = codeunits(name)
    i = 1
    while i <= length(nb) && i <= length(eb) && eb[i] == nb[i]
        i += 1
    end
    i <= length(nb) && return nothing                       # *name != EOS
    i > length(eb) && return ""                             # *e == EOS: the pointer at the terminator
    eb[i] == UInt8('=') || return nothing
    return String(eb[(i + 1):end])
end

# ── LEFTROWS7: the features, memory and error-text rows of pl-os.c ───────────────────────────────────────────────────────────

# PORT: pl-os.c OsError
# DIVERGES: `errno` is an argument (the zero-argument method reads Julia's `Libc.errno()`, the calling task's); the text is a
# `String`, where upstream returns a `char *` into `strerror`'s buffer.
"The text of the OS error `errno` (pl-os.c: `strerror(errno)`)."
OsError(errno::Integer)::String = Base.Libc.strerror(errno)
OsError()::String = OsError(Int(Base.Libc.errno()))

# PORT: pl-os.c CpuCount
# DIVERGES: `Sys.CPU_THREADS` (libuv's count of the online processors, as `sysconf(_SC_NPROCESSORS_ONLN)` answers it) is the
# number, where upstream calls `sysconf`; the `/proc/cpuinfo` and the `return 0` branches of other builds stay out.
"The number of processors online (pl-os.c)."
CpuCount()::Int = Sys.CPU_THREADS

# PORT: pl-os.c setOSPrologFlags
# DIVERGES: the database is an argument; `PL_set_prolog_flag("cpu_count", PL_INTEGER, n)` is `setPrologFlag` on its table.
"Define the flag `cpu_count` when the processor count is known: more than 0 (pl-os.c)."
function setOSPrologFlags(gd::PL_global_data)::Nothing
    cpu_count = CpuCount()
    cpu_count > 0 && setPrologFlag(gd, "cpu_count", FT_INTEGER, cpu_count)
    return nothing
end

# PORT: pl-os.c UsedMemory
# DIVERGES: upstream returns `getrusage`'s `ru_idrss` when non-zero (always 0 on Linux), else `heapUsed()` (pl-alloc.c), the C heap in
# use, which Julia cannot tell: 0, the answer swipl gives without `malloc` statistics (see `qp_statistics`, src/pl-prims.jl).
"The memory in use (pl-os.c); 0."
UsedMemory()::Int = 0

# ORIGINAL (S13DIVFLAG3): Linux's `RLIMIT_DATA` (<sys/resource.h>), which `getrlimit` takes.
"`RLIMIT_DATA` (Linux): the limit on the data of the process."
const RLIMIT_DATA = Cint(2)

# PORT: pl-os.c FreeMemory
# DIVERGES: the `uintptr_t` is an `Int`, so the unlimited answer `(uintptr_t)-1` is -1, as statistics/2 shows it.
"The memory still free: the soft limit `RLIMIT_DATA` less `UsedMemory()`, -1 without a limit (pl-os.c)."
function FreeMemory()::Int
    used = UsedMemory()
    limit = Ref((UInt64(0), UInt64(0)))                         # struct rlimit: rlim_cur, rlim_max
    rc = ccall((:getrlimit, LIBC), Cint, (Cint, Ref{NTuple{2, UInt64}}), RLIMIT_DATA, limit)
    if rc == 0
        rlim_cur = limit[][1]
        rlim_cur == typemax(UInt64) && return -1                # RLIM_INFINITY
        return (rlim_cur - used % UInt64) % Int
    end
    return 0
end

# PORT: pl-os.c ResetStdin
# DIVERGES: the process's `Sinput` is not kept apart from `user_input` by the kernel (a host rebinds the slot), so the typed-ahead text is dropped from
# `user_input` only where it is a terminal (`SIO_ISATTY`): a stream of a host or a test that holds the text to be read is left alone.
# `GD->os.org_terminal = *Sinput->functions` (the terminal read function `Sread_terminal` wraps) is not made: a stream keeps
# its own function set beside `iofunctions`, and `Sread_terminal` reads through it (`S_read_wrapped`).
"Drop the text typed ahead on the terminal: empty the buffer of `user_input` when it is a terminal (pl-os.c)."
function ResetStdin(ld::PL_local_data)::Nothing
    s = Suser_input(ld)
    if s !== nothing && (s.flags & SIO_ISATTY) != 0
        s.bufp = s.limitp = s.buffer                    # Sinput->limitp = Sinput->bufp = Sinput->buffer
    end
    return nothing
end

# PORT: pl-os.c ResetTty
# DIVERGES: see `ResetStdin`. `Sinput`, `Soutput` and `Serror` are arguments, by default the streams in the slots of `ld`
# (`initIO` passes them: its slots are not filled yet). The function block is per local data, as the streams are, not per
# process: it is made where the input stream has none, so a stream a host put in a slot (`set_standard_stream!`) gets one
# at the next call, where upstream's `Sinput` is one object for good. `@nospecialize`: three unions are eight combinations, more than
# inference splits, so the call with the defaults was a runtime dispatch (JET).
"Prepare the terminal for a read of the user: drop typed-ahead input, read the standard streams with `Sread_terminal`, ask for the prompt (pl-os.c)."
function ResetTty(
    ld::PL_local_data,
    @nospecialize(sin::Union{Nothing, IOSTREAM}=Suser_input(ld)),
    @nospecialize(sout::Union{Nothing, IOSTREAM}=Suser_output(ld)),
    @nospecialize(serr::Union{Nothing, IOSTREAM}=Suser_error(ld))
)::Nothing
    ResetStdin(ld)
    if sin !== nothing && sin.iofunctions === nothing   # !GD->os.iofunctions.read
        io = wrappedIO(LDTable([ld]), 1, false, UInt32(0))
        sin.iofunctions = io                            # Sinput->functions = &GD->os.iofunctions
        sout === nothing || (sout.iofunctions = io)     # Soutput->functions
        serr === nothing || (serr.iofunctions = io)     # Serror->functions
    end
    ld.prompt_next = true                               # LD->prompt.next = true
    return nothing
end

# PORT: pl-os.c Getenv
# (src/os/pl-os.c:2519-2528)
# DIVERGES: the value is the answer (`nothing` for NULL); `len` is the size of the caller's buffer: a value of `len` bytes or more does not fit.
"The value of the environment variable `name` if it is set and shorter than `len` bytes (default `PATH_MAX`), else `nothing` (pl-os.c)."
function Getenv(name::String, len::Int=PATH_MAX)::Union{Nothing, String}
    v = getenv3(name)
    v === nothing && return nothing
    return ncodeunits(v) < len ? v : nothing        # l != (size_t)-1 && l < len
end

# ORIGINAL (INIT12): pl-os.c:135 `#define DEFAULT_PATH "/bin:/usr/bin"` and the `PATHSEP` of the Unix branch (pl-os.c:3181).
"The search path `Which` uses where `PATH` is not set (pl-os.c `DEFAULT_PATH`)."
const DEFAULT_PATH = "/bin:/usr/bin"
"The separator of the elements of `PATH` (pl-os.c `PATHSEP`, Unix)."
const PATHSEP = ':'

# PORT: pl-os.c okToExec
# (src/os/pl-os.c:3180-3191, the branch without EXEC_EXTENSIONS)
# DIVERGES: the answer is the name or `nothing` (NULL).
"`s` if it is a regular file that can be executed (`stat` and `access(s, X_OK)`), else `nothing` (pl-os.c)."
function okToExec(s::String)::Union{Nothing, String}
    st = statfunc(s)
    if !(st isa Int) && isfile(st) && AccessFile(s, ACCESS_EXECUTE)
        return s
    end
    return nothing
end

# PORT: pl-os.c Which
# (src/os/pl-os.c:3195-3258, the Unix branch)
# DIVERGES: the answer is the full name or `nothing` (NULL) (upstream copies it into `fullname`); the element too long to take the program
# (`dir/program` of `PATH_MAX` bytes or more) is skipped, as upstream's `continue`.
"""
    Which(program) -> Union{Nothing, String}

The executable `program`: itself where it holds a `/` or starts with `.` or is absolute, else the first directory of `\$PATH`
(`DEFAULT_PATH` without it) that holds it; an empty element of `PATH` stands for `program` in the working directory (pl-os.c).
"""
function Which(program::String)::Union{Nothing, String}
    if IsAbsolutePath(program) || startswith(program, '.') || occursin('/', program)
        return okToExec(program)
    end
    path = getenv3("PATH")
    path === nothing && (path = DEFAULT_PATH)
    pb = codeunits(path)
    n = length(pb)
    i = 1
    while i <= n
        if pb[i] == UInt8(PATHSEP)
            e = okToExec(program)
            e === nothing || return e
            i += 1                              # path++
        else
            j = i
            while j <= n && pb[j] != UInt8(PATHSEP)
                j += 1
            end
            dir = String(pb[i:(j - 1)])
            i = j <= n ? j + 1 : j              # skip ':'
            ncodeunits(dir) + ncodeunits(program) + 2 > PATH_MAX && continue
            e = okToExec(OsPath(string(dir, "/", program)))
            e === nothing || return e
        end
    end
    return nothing
end

# PORT: pl-os.c findExecutable
# (src/os/pl-os.c:3104-3153, the non-Windows branch; `__unix__` handles an `#!` script)
# DIVERGES: the answer is the name (upstream copies it into `buffer`); the caller's `av0` may be `nothing` (NULL). Where `Which` finds the
# file and it begins with `#!`, the answer is the interpreter's name (the first word after the `#!`), as upstream's.
"""
    findExecutable(av0) -> Union{Nothing, String}

The executable `av0` names: through `Which`, and the interpreter if the file is a `#!` script; `av0` itself where the search finds
nothing; `nothing` for no name or one `PrologPath` refuses (pl-os.c).
"""
function findExecutable(av0::Union{Nothing, String})::Union{Nothing, String}
    av0 === nothing && return nothing
    buf = PrologPath(av0)
    buf === nothing && return nothing
    file = Which(buf)
    if file !== nothing
        data = try
            open(io -> read(io, PATH_MAX - 1), file, "r")      # open(file, O_RDONLY); read(fd, buf, sizeof(buf)-1)
        catch e
            e isa Union{Base.IOError, SystemError} || rethrow()
            return file                                        # if ( (fd = open(...)) < 0 )
        end
        nd = length(data)
        if nd > 0 && data[1] == UInt8('#') && length(data) > 1 && data[2] == UInt8('!')
            k = 3
            while k <= nd && data[k] != 0x00 && data[k] < 0x80 && isBlank(Int(data[k]))
                k += 1                                         # while(*s && isBlank(*s)) s++
            end
            q = k
            while q <= nd && data[q] != 0x00 && !(data[q] < 0x80 && isBlank(Int(data[q])))
                q += 1                                         # for(q=s; *q && !isBlank(*q); q++)
            end
            return String(data[k:(q - 1)])
        end
    end
    return file === nothing ? buf : file
end

# PORT: pl-os.c initEnviron
# (src/os/pl-os.c:2640-2644, the HAVE_PUTENV or HAVE_SETENV branch: the body is empty)
"Prepare the environment functions: nothing, `setenv(3)` is used (pl-os.c)."
initEnviron()::Nothing = nothing

# PORT: pl-os.c clean_tmp_dir
# (src/os/pl-os.c:652-662)
# DIVERGES: the cache of the atom and text of the flag `tmp_dir` it frees does not exist (see `tmp_dir`).
"Free the cached name of the temporary directory: none is kept (pl-os.c)."
clean_tmp_dir()::Nothing = nothing

# PORT: pl-os.c initOs
# (src/os/pl-os.c:155-174, the non-Windows branch)
# DIVERGES: the database and the local data are arguments (upstream's `GD` and `GET_LD`).
"Initialise the OS layer: forget the cached directory and mark the file names case sensitive and case preserving (pl-os.c)."
function initOs(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    initExpand!(gd)
    initEnviron()
    setPrologFlagMask!(ld, PLFLAG_FILE_CASE)
    setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)
    return true
end

# PORT: pl-os.c cleanupOs
# (src/os/pl-os.c:177-181)
# DIVERGES: the local data is the argument (upstream's `GET_LD`); its database's table is freed by `cleanupExpand!`, a local data without a
# database has no table to free, and `PL_changed_cwd` is `cleanupExpand`'s second half.
"Clean up the OS layer: `cleanupExpand` and `clean_tmp_dir` (pl-os.c)."
function cleanupOs(ld::PL_local_data)::Nothing
    gd = ld.GD
    gd === nothing || cleanupExpand!(gd)
    PL_changed_cwd(ld)
    clean_tmp_dir()
    return nothing
end

# ----- INIT16: the generator `_PL_Random` draws from (swipl-devel 18168e629eab, src/os/pl-os.c:500-590) -----

# PORT: pl-os.c setRandom
# (src/os/pl-os.c:522-546, the HAVE_GETTIMEOFDAY and HAVE_SRANDOM branch)
# DIVERGES: the seed is a `UInt32` or `nothing` (NULL); the
# `__WINDOWS__` and the `time()` seeds are the branches of other platforms.
"""
    setRandom(seedp) -> Nothing

Seed the C library's generator with `seedp` (`nothing`: `tv_sec + tv_usec` of the time of day) plus `PL_thread_self()` (`srandom`, pl-os.c).
"""
function setRandom(seedp::Union{Nothing, UInt32})::Nothing
    if seedp !== nothing
        seed = seedp
    else
        tp = Libc.TimeVal()                     # gettimeofday(&tp, NULL)
        seed = (Int64(tp.sec) + Int64(tp.usec)) % UInt32    # (unsigned int)(tp.tv_sec + tp.tv_usec)
    end
    seed += PL_thread_self() % UInt32           # -1 without an engine: wraps, as the C sum
    ccall((:srandom, LIBC), Cvoid, (Cuint,), seed)
    return nothing
end

# ORIGINAL (INIT16): `random()` of the C library, a number from 0 to 2^31 - 1: the one call `_PL_Random` makes four times.
"The next number of the C library's `random()` generator."
_c_random()::Int = Int(ccall((:random, LIBC), Clong, ()))

# PORT: pl-os.c _PL_Random
# (src/os/pl-os.c:554-577, the HAVE_RANDOM branch)
# DIVERGES: the local data is an argument (upstream's `GET_LD`).
"""
    _PL_Random(ld) -> UInt64

A random number of 64 bits from four draws of `random()`, shifted 0, 15, 30 and 45 bits and combined with xor; the generator is seeded by `setRandom(nothing)` at
the first call of each thread (pl-os.c).
"""
function _PL_Random(ld::PL_local_data)::UInt64
    if !ld.os_rand_initialised
        setRandom(nothing)
        ld.os_rand_initialised = true
    end
    l = UInt64(_c_random())
    l ⊻= UInt64(_c_random()) << 15
    l ⊻= UInt64(_c_random()) << 30
    l ⊻= UInt64(_c_random()) << 45
    return l
end

# ----- INIT17: the terminal functions of pl-os.c (swipl-devel 18168e629eab, src/os/pl-os.c:2106-2380 and 2750-2890) -----
# DIVERGES (all of them): the kernel's streams are Julia IO with no descriptor (`Sfileno`), so the functions that read `Sfileno(Suser_input|output|error)` take the
# descriptors as arguments; `struct termios` is the record `Termios` of Linux (glibc, 60 bytes); the three globals of pl-file.c `ttytab`, `ttymodified`, `ttyfileno`
# and `SetTtyState`'s `static bool MTOK_warned` are the record `TtyGlobals` an argument. Linux values stand for the C macros (`TCSANOW`, `TIOCSCTTY`, ...).

# ORIGINAL (INIT17): Linux's values of the macros the terminal functions use (<termios.h>, <fcntl.h>, <asm-generic/ioctls.h>, <errno.h>).
"`ISIG` in `c_lflag` (Linux, octal 0000001): the terminal's signal characters."
const ISIG = UInt32(0x00000001)
"The index of `VTIME` in `c_cc` (Linux)."
const VTIME = 5
"The index of `VMIN` in `c_cc` (Linux)."
const VMIN = 6
"`TCSANOW` (Linux)."
const TCSANOW = Cint(0)
"`TIOCSCTTY` (Linux)."
const TIOCSCTTY = Culong(0x540E)
"`F_GETFD` (Linux)."
const F_GETFD = Cint(1)
"`F_SETFD` (Linux)."
const F_SETFD = Cint(2)
"`F_DUPFD_CLOEXEC` (Linux)."
const F_DUPFD_CLOEXEC = Cint(1030)
"`FD_CLOEXEC` (Linux)."
const FD_CLOEXEC = Cint(1)
"`O_RDWR` (Linux)."
const O_RDWR = Cint(2)
"`O_NOCTTY` (Linux)."
const O_NOCTTY = Cint(0x100)
"`O_CLOEXEC` (Linux)."
const O_CLOEXEC = Cint(0x80000)
"`EIO` (Linux)."
const EIO = 5
"`ENXIO` (Linux)."
const ENXIO = 6
"`ENOTTY` (Linux)."
const ENOTTY = 25

# ORIGINAL (INIT17): one `ccall` for each C function of the terminal group; each answers what the C answers, the errno being `Libc.errno()` after it.
"`isatty(fd)`."
_c_isatty(fd::Integer)::Bool = ccall((:isatty, LIBC), Cint, (Cint,), fd) == 1
"`tcgetsid(fd)`: the session of the terminal, -1 on error."
_c_tcgetsid(fd::Integer)::Int = Int(ccall((:tcgetsid, LIBC), Cint, (Cint,), fd))
"`getsid(pid)`."
_c_getsid(pid::Integer)::Int = Int(ccall((:getsid, LIBC), Cint, (Cint,), pid))
"`setsid()`: the new session, -1 on error."
_c_setsid()::Int = Int(ccall((:setsid, LIBC), Cint, ()))
"`ioctl(fd, req, arg)` with an integer argument."
_c_ioctl(fd::Integer, req::Culong, arg::Integer)::Int =
    Int(ccall((:ioctl, LIBC), Cint, (Cint, Culong, Cint...), fd, req, arg))
"`fcntl(fd, cmd, arg)`."
_c_fcntl(fd::Integer, cmd::Cint, arg::Integer)::Int =
    Int(ccall((:fcntl, LIBC), Cint, (Cint, Cint, Cint...), fd, cmd, arg))
"`tcgetattr(fd, tio)`: 0 on success."
_c_tcgetattr(fd::Integer, tio::Base.RefValue{Termios})::Int =
    Int(ccall((:tcgetattr, LIBC), Cint, (Cint, Ref{Termios}), fd, tio))
"`tcsetattr(fd, TCSANOW, tio)`: 0 on success."
_c_tcsetattr(fd::Integer, tio::Base.RefValue{Termios})::Int =
    Int(ccall((:tcsetattr, LIBC), Cint, (Cint, Cint, Ref{Termios}), fd, TCSANOW, tio))
"`cfmakeraw(tio)`: the settings in `tio` made raw."
_c_cfmakeraw(tio::Base.RefValue{Termios})::Nothing =
    ccall((:cfmakeraw, LIBC), Cvoid, (Ref{Termios},), tio)
"`ttyname_r(fd, buf, size)`: 0 on success."
_c_ttyname_r(fd::Integer, buf::Vector{UInt8})::Int =
    Int(ccall((:ttyname_r, LIBC), Cint, (Cint, Ptr{UInt8}, Csize_t), fd, buf, length(buf)))
"`dup2(old, new)`."
_c_dup2(old::Integer, new::Integer)::Int =
    Int(ccall((:dup2, LIBC), Cint, (Cint, Cint), old, new))
"`open(path, flags)`."
_c_open(path::String, flags::Cint)::Int =
    Int(ccall((:open, LIBC), Cint, (Cstring, Cint), path, flags))
"`close(fd)`."
_c_close(fd::Integer)::Int = Int(ccall((:close, LIBC), Cint, (Cint,), fd))

# PORT: pl-os.c GetTtyState
# (src/os/pl-os.c:2239-2252, the HAVE_TCSETATTR branch)
# DIVERGES: `tio` is a reference the call fills.
"Read the settings of the terminal `fd` into `tio` (zeroed first); false when `tcgetattr` fails (pl-os.c)."
function GetTtyState(fd::Integer, tio::Base.RefValue{Termios})::Bool
    tio[] = Termios()                               # memset(tio, 0, sizeof(*tio))
    _c_tcgetattr(fd, tio) != 0 && return false
    return true
end

# PORT: pl-os.c SetTtyState
# (src/os/pl-os.c:2254-2292, the HAVE_TCSETATTR branch)
# DIVERGES: the database, the local data and `tty` (pl-file.c's three globals and `MTOK_warned`) are arguments; `warning()` is src/pl-init.jl's, whose answer
# (false) is the answer; the `DEBUG(MSG_TTY, ...)` line is not written. The `memcmp` is `==` on the record.
"""
    SetTtyState(gd, ld, tty, fd, tio) -> Bool

Set the terminal `fd` to `tio` at once. A failure that says the terminal is gone (`EIO`, `EBADF`, `ENXIO`, `ENOTTY`) answers false silently; any other failure warns once
(`Failed to set terminal: <error>`, `warning`: false) and later ones go on to the tail. At the tail the descriptor of the saved state (`tty.fileno`) records in
`tty.modified` whether `tio` differs from the saved settings (pl-os.c).
"""
function SetTtyState(
    gd::PL_global_data{T}, ld::PL_local_data{T}, tty::TtyGlobals, fd::Integer,
    tio::Termios
)::Bool where {T}
    if _c_tcsetattr(fd, Ref(tio)) != 0
        errnum = Libc.errno()
        if errnum == EIO || errnum == EBADF || errnum == ENXIO || errnum == ENOTTY
            return false
        end
        if !tty.warned
            tty.warned = true
            return warning(gd, ld, string("Failed to set terminal: ", OsError(errnum)))
        end
    end

    if fd == tty.fileno && tty.tab.state !== nothing
        tty.modified = tty.tab.state != tio
    end
    return true
end

# PORT: pl-os.c adopt_ctty
# (src/os/pl-os.c:2777-2783)
# DIVERGES: the descriptor 0 (upstream's literal in the C), as the child of `System()` has it.
"""
    adopt_ctty() -> Nothing

If descriptor 0 is a terminal of another session, start a session of our own and make that terminal its controlling terminal (`setsid`, `TIOCSCTTY`). Called in the
child between the `dup2`s and the exec; in a process that must keep its session, never (pl-os.c).
"""
function adopt_ctty()::Nothing
    if _c_isatty(0) && _c_tcgetsid(0) != _c_getsid(0)
        if _c_setsid() != -1
            _c_ioctl(0, TIOCSCTTY, 0)
        end
    end
    return nothing
end

# PORT: pl-os.c ctty_state
# (src/os/pl-os.c:2812-2819)
# DIVERGES: the device name is a `String`, `PATH_MAX` bytes of the C buffer being its limit.
"What `save_ctty` records of one of the three standard descriptors (pl-os.c `ctty_state`)."
mutable struct ctty_state
    fd::Int             # descriptor of the stream
    dup::Int            # our private copy, -1 if none
    valid::Bool         # we can restore it
    tio::Termios        # settings to restore
    name::String        # device to open again
end
ctty_state() = ctty_state(-1, -1, false, Termios(), "")

# PORT: pl-os.c dup_cloexec
# (src/os/pl-os.c:2821-2833, the F_DUPFD_CLOEXEC branch)
"A duplicate of `fd` that is closed on exec, -1 on error (pl-os.c)."
dup_cloexec(fd::Integer)::Int = _c_fcntl(fd, F_DUPFD_CLOEXEC, 0)

# PORT: pl-os.c save_ctty
# (src/os/pl-os.c:2835-2851)
# DIVERGES: the descriptors `Sfileno(Suser_input)`, `Sfileno(Suser_output)` and `Sfileno(Suser_error)` are the argument and the three records the answer; `ttyname_r`'s
# buffer is cut at its NUL.
"""
    save_ctty(fds) -> Vector{ctty_state}

For each of the three descriptors `fds`: when it is a terminal of another session whose name and settings can be read and that can be duplicated, record the name,
the settings and a close-on-exec duplicate and mark the record valid (pl-os.c).
"""
function save_ctty(fds::NTuple{3, Int})::Vector{ctty_state}
    state = [ctty_state() for _ in 1:3]
    for i in 1:3
        cs = state[i]
        cs.dup = -1
        cs.fd = fds[i]
        ok = cs.fd >= 0 && _c_isatty(cs.fd) && _c_tcgetsid(cs.fd) != _c_getsid(0)
        if ok
            buf = Vector{UInt8}(undef, PATH_MAX)
            ok = _c_ttyname_r(cs.fd, buf) == 0
            ok && (cs.name = String(buf[1:(findfirst(==(0x00), buf)::Int - 1)]))
        end
        if ok
            t = Ref(Termios())
            ok = _c_tcgetattr(cs.fd, t) == 0
            ok && (cs.tio = t[])
        end
        if ok
            cs.dup = dup_cloexec(cs.fd)
            ok = cs.dup >= 0
        end
        cs.valid = ok
    end
    return state
end

# PORT: pl-os.c close_ctty
# (src/os/pl-os.c:2853-2859)
"Close the duplicates `save_ctty` made (pl-os.c)."
function close_ctty(state::Vector{ctty_state})::Nothing
    for i in 1:3
        state[i].dup >= 0 && _c_close(state[i].dup)
    end
    return nothing
end

# PORT: pl-os.c restore_ctty
# (src/os/pl-os.c:2861-2890)
# DIVERGES: the `DEBUG(MSG_TTY, ...)` line is not written.
"""
    restore_ctty(state) -> Nothing

For each record with a duplicate: if the duplicate is dead (the terminal was revoked) and the descriptor is dead too, open the device again, `dup2` it onto the descriptor
(close-on-exec set), then put the saved settings back; at the end close the duplicate (pl-os.c).
"""
function restore_ctty(state::Vector{ctty_state})::Nothing
    for i in 1:3
        cs = state[i]
        cs.dup < 0 && continue                      # nothing we could restore

        tio = Ref(Termios())
        if _c_tcgetattr(cs.dup, tio) < 0            # our copy died: it was revoked
            if _c_tcgetattr(cs.fd, tio) < 0         # and nobody reconnected it yet
                fd = _c_open(cs.name, O_RDWR | O_NOCTTY | O_CLOEXEC)
                if fd >= 0
                    _c_dup2(fd, cs.fd)              # dup2() does not carry O_CLOEXEC
                    flags = _c_fcntl(cs.fd, F_GETFD, 0)
                    flags != -1 && _c_fcntl(cs.fd, F_SETFD, flags | FD_CLOEXEC)
                    _c_close(fd)
                end
            end
            _c_tcsetattr(cs.fd, Ref(cs.tio))        # the revoke reset these
        end

        _c_close(cs.dup)
    end
    return nothing
end

# PORT: pl-os.c PushTty
# (src/os/pl-os.c:2294-2346, the O_HAVE_TERMIO branch with HAVE_TCSETATTR and HAVE_CFMAKERAW)
# DIVERGES: the database and the local data are arguments; where the process end of `sysError` returns the answer is false; a stream over Julia IO (`Sjulia_io`, the standard streams) carries no
# descriptor (`Sfileno` -1), so its terminal settings are left alone and only the stream's mode moves; the `DEBUG(MSG_TTY, ...)` lines are not written.
"""
    PushTty(gd, ld, s, buf, mode) -> Bool

Record the terminal mode of `s` in `buf` and put the terminal into `mode` (`TTY_RAW`: no echo, no line editing, signals still delivered, output modes kept;
`TTY_SAVE`: only save the settings in `buf`). True and nothing done when `s` is no terminal or the flag `tty_control` is false (pl-os.c).
"""
function PushTty(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, buf::ttybuf, mode::Int
)::Bool where {T}
    buf.mode = Sttymode(s)
    buf.state = nothing

    (s.flags & SIO_ISATTY) == 0 && return true              # not a terminal
    truePrologFlag(ld, PLFLAG_TTY_CONTROL) || return true

    Sset_ttymode(s, mode)

    fd = Sfileno(s)
    (fd < 0 || !_c_isatty(fd)) && return true

    saved = Ref(Termios())
    ok = GetTtyState(fd, saved)
    buf.state = saved[]
    ok || return false

    tio = Ref(saved[])                                      # structure copy

    if mode == TTY_RAW
        _c_cfmakeraw(tio)
        r = tio[]
        cc = Base.setindex(r.c_cc, 0x00, VTIME + 1)
        cc = Base.setindex(cc, 0x01, VMIN + 1)
        tio[] = Termios(r.c_iflag, saved[].c_oflag, r.c_cflag, r.c_lflag | ISIG,  # do not change output modes
            r.c_line, cc, r.c_ispeed, r.c_ospeed)
    elseif mode == TTY_SAVE
        return true
    else
        sysError(gd, ld, "Unknown PushTty() mode: $mode")
        return false
    end

    return SetTtyState(gd, ld, gd.os_tty, fd, tio[])
end

# PORT: pl-os.c PopTty
# (src/os/pl-os.c:2354-2379)
# DIVERGES: the database and the local data are arguments and the local data always exists, so the flag `tty_control` is always tested; `do_free` drops the record.
"""
    PopTty(gd, ld, s, buf, do_free) -> Bool

Restore the terminal mode `buf` recorded for `s` and, when settings were saved and `tty_control` is true, the terminal's settings; `do_free` drops the saved
settings (pl-os.c).
"""
function PopTty(
    gd::PL_global_data{T}, ld::PL_local_data{T}, s::IOSTREAM, buf::ttybuf, do_free::Bool
)::Bool where {T}
    rc = true

    Sset_ttymode(s, buf.mode)

    state = buf.state
    if state !== nothing
        if truePrologFlag(ld, PLFLAG_TTY_CONTROL)
            fd = Sfileno(s)
            fd >= 0 && (rc = SetTtyState(gd, ld, gd.os_tty, fd, state))
        end

        do_free && (buf.state = nothing)
    end

    return rc
end
