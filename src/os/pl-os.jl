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
# has no ttys, so only the `SIO_RAW` flag moves (`PushTty`/`PopTty` stay out, see src/pl-read.jl's note).
# Since W12-TMPFILES: the temporary-file registry at the end of the file (`TemporaryFile`, `DeleteTemporaryFile`, `RemoveTemporaryFiles`).
# Since S13 (class A rows): `Getenv`, `matchName`, `clock_jitter` (ported, not yet called: `CpuTime` and `WallTime` take no local data),
# `ResetStdin`, `ctty_state`/`close_ctty`, `free_tmp_symbol`, and `dir_key`/`lookupCanonicalDirFromId` over the database's `os_dir_table`.
# Unwritten: the rest of pl-os.c (the signals), the Windows and HAVE_TIMES branches.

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
# upstream's. `clock_jitter` (the `mitigate_spectre` flag) is ported below but not applied: there is no local data here.
"""
    CpuTime(which) -> Float64

The CPU seconds the whole process has used (pl-os.c; `which` is `CPU_USER` or `CPU_SYSTEM`, which the
`clock_gettime` branch does not tell apart).
"""
function CpuTime(which::Int)::Float64
    t = _clock_gettime(CLOCK_PROCESS_CPUTIME_ID)                 # if clock_gettime(...) == 0
    return t === nothing ? 0.0 : t
end

# PORT: pl-os.c WallTime
# DIVERGES: `clock_jitter` (the `mitigate_spectre` flag) is ported below but not applied: there is no local data here.
"The seconds since the Epoch, to the nanosecond (`clock_gettime(CLOCK_REALTIME)`, pl-os.c)."
function WallTime()::Float64
    t = _clock_gettime(CLOCK_REALTIME)
    return t === nothing ? time() : t           # (no fallback upstream: the call cannot fail)
end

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

# PORT: pl-os.c Pause
# DIVERGES: Julia's `sleep` (a timer on the scheduler, so other tasks run meanwhile and the resolution
# is the millisecond) where upstream calls `nanosleep` and handles `EINTR` (`PL_handle_signals`: no
# signals here). `nanosleep` fails with `EINVAL` for a time it cannot represent — a NaN, an infinity, or
# 2^63 seconds and more — and upstream then returns true at once, which is kept; a negative time
# succeeds without waiting.
"Suspend execution `t` seconds (pl-os.c `Pause`); true."
function Pause(t::Float64)::Bool
    t < 0.0 && return true
    t < 9.223372036854775807e18 || return true                  # NaN, ±Inf, too big: EINVAL
    sleep(min(t, 1.0e15))
    return true
end

# PORT: pl-os.c prog_shell
# DIVERGES: `ld` is an argument and the flag is read from the database (`_query_gd`); the text of the atom is its
# `String` (`PL_get_chars(…, CVT_ATOM|REP_MB)`, UTF-8). `POSIX_SHELL` is `/bin/sh` (the flag's default, src/os/pl-prologflag.jl).
"The shell `System` runs a command with: the flag `posix_shell`, else `/bin/sh` (pl-os.c)."
function prog_shell(ld::PL_local_data{T})::String where {T}
    a = PL_current_prolog_flag(_query_gd(ld), mk_sym(T, :posix_shell), :atom)
    return a === nothing ? "/bin/sh" : sym_text(a)
end

# PORT: pl-os.c System
# (the `__unix__` branch, pl-os.c:2917-3033)
# DIVERGES: `fork`/`execve`/`waitpid` are Julia's `run` of the command `shell -c cmd` with the environment variable
# `PROLOGCHILD=yes` (`Setenv("PROLOGCHILD", "yes")` in the child), the child's descriptors 0, 1 and 2 being the process's own
# (`Base.stdin`, `Base.stdout`, `Base.stderr`: the kernel's user streams are Julia IOs without a descriptor, where upstream
# dup2()s `Sfileno(Suser_input|output|error)`); `argv[0]` is the full path of the shell, not its `BaseName`. Unwritten: the
# controlling-terminal hand-over (`O_ADOPT_CTTY`), `PL_cleanup_fork`, ignoring SIGINT and resetting SIGTSTP while waiting
# (the kernel has no signal handlers), `ERR_SHELL_FAILED` (a failed wait: Julia's `run` has none). A spawn that fails raises
# `system_error` with the text of `errno`, as upstream's failed `fork`.
"""
    System(ld, cmd) -> Int

Run `cmd` through the shell and wait for it (pl-os.c): the exit status; a child killed by a signal raises
`shell(signal(Sig), Cmd)` and answers 1.
"""
function System(ld::PL_local_data{T}, cmd::String)::Int where {T}
    shell = prog_shell(ld)
    c = addenv(Cmd(String[shell, "-c", cmd]), "PROLOGCHILD" => "yes")
    p = try
        run(
            pipeline(
                ignorestatus(c);
                stdin=Base.stdin,
                stdout=Base.stdout,
                stderr=Base.stderr
            )
        )::Base.Process
    catch e
        e isa Base.IOError || rethrow()
        PL_error(ld, "shell", 2, MSG_ERRNO, ERR_SYSCALL, "fork", -Int(e.code))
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

# ORIGINAL (LB2b): the byte at 0-based offset `i` of the padded buffer `b`, NUL outside it — what the C code reads
# through `in[1]`, `out[-1]` and `strlen`'s terminator.
_cfn_at(b::Vector{UInt8}, i::Int)::UInt8 = (i >= 0 && i < length(b)) ? b[i + 1] : 0x00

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
# ENAMETOOLONG` (the result would need `PATH_MAX` bytes or more); `lowercase(::Char)` (Julia's simple
# Unicode case mapping) stands in for `makeLowerW` (`PL_tolower`, src/pl-umap.c); only reached when the
# `file_name_case_handling` flag is not `case_sensitive` (the default on Linux is).
"The name `s` with every code point lower-cased, or `nothing` when it gets too long (pl-os.c)."
function utf8_path_lwr(s::String)::Union{Nothing, String}
    io = IOBuffer()
    o = 0
    for c in s
        lc = lowercase(c)
        w = ncodeunits(lc)
        o >= PATH_MAX - 6 && o + w >= PATH_MAX && return nothing
        write(io, lc)
        o += w
    end
    return String(take!(io))
end

# PORT: pl-os.c canonicalisePath
# DIVERGES: `ld` is an argument and the result is a `String`, or `nothing` after raising
# `representation_error(max_path_length)`; NOT PORTED: the `O_XOS` case-preserving branch.
"""
    canonicalisePath(ld, path) -> String or nothing

`canonicaliseFileName`, then lower-cased unless the `file_name_case_handling` flag says the file system is
case-sensitive (pl-os.c).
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

# ORIGINAL: the byte offset of `pw_dir` in `struct passwd`, known only where the layout is: Linux 64-bit (name 0, passwd 8, uid 16, gid 20,
# gecos 24, dir 32, shell 40), `nothing` elsewhere, never a guessed offset (Julia's Base.Libc has no passwd struct).
function _passwd_dir_offset(islinux::Bool, wordsize::Int)::Union{Nothing, Int}
    return (islinux && wordsize == 64) ? 32 : nothing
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

# PORT: pl-os.c expandVars
# DIVERGES: `ld` is an argument and the result a `String`, or `nothing` after raising the error; the `~` of the
# user's own home reads `HOME` each time (upstream caches it in `GD->os.myhome`, and `~user`'s directory in
# `GD->os.fred`/`fredshome`: not cached here, each `~user` asks getpwnam(3) again); `~user` reads pw_dir at a byte offset
# of `struct passwd` that is known on Linux 64-bit only (`_passwd_dir_offset`), and is refused by name (NotPortedError)
# on any other platform; a user that does not exist raises `existence_error(user, Name)` when `fileerrors` is set.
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
            home = getenv3("HOME")
            value = (home !== nothing && PrologPath(home) !== nothing) ? home : "/"
        else                                                    # ~fred
            off = _passwd_dir_offset(Sys.islinux(), Sys.WORD_SIZE)
            off === nothing &&
                throw(
                    NotPortedError{T}(
                        mk_sym(T, :user),
                        "expandVars: ~user (getpwnam) off Linux 64-bit",
                        "R2"
                    )
                )
            dir = _getpwnam_dir(user, off)
            if dir === nothing                                  # !(pwent = getpwnam(user))
                if truePrologFlag(ld, PLFLAG_FILEERRORS)
                    name = PL_new_term_ref(ld)
                    PL_put_atom(ld, name, mk_sym(T, Symbol(user)))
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
                value = getenv3(var)
                if value === nothing
                    if truePrologFlag(ld, PLFLAG_FILEERRORS)
                        name = PL_new_term_ref(ld)
                        PL_put_atom(ld, name, mk_sym(T, Symbol(var)))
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
    gd === nothing || (gd.paths_CWDdir = "")
    return nothing
end

# PORT: pl-os.c cwd_unlocked as PL_cwd
# DIVERGES: returns the directory (with its closing `/`), or `nothing` after raising the error; with no database
# (`ld.GD`, set by `PL_open_query`) there is no cache and the OS is asked every time. `pwd()` is `getcwd(3)`
# through libuv, whose failure carries the `errno`.
"""
    PL_cwd(ld) -> String or nothing

The current working directory, canonical and ending in `/`, cached in `GD->paths.CWDdir` (pl-os.c).
"""
function PL_cwd(ld::PL_local_data{T})::Union{Nothing, String} where {T}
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

# PORT: pl-os.c is_cwd
"Is `dir` the cached working directory (pl-os.c)?"
function is_cwd(ld::PL_local_data, dir::String)::Bool
    gd = ld.GD
    return gd !== nothing && !isempty(gd.paths_CWDdir) && dir == gd.paths_CWDdir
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
    gd === nothing || (gd.paths_CWDdir = tmp)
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
# (`O_XOS`, `_wtempnam`) stays unwritten (Linux kernel). No PL_LOCK(L_OS): one thread.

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
    a = current_prolog_flag_atom(_query_gd(ld), mk_sym(T, :tmp_dir))
    (a === nothing || kind(a) !== SYM || is_reserved_symbol(a) || is_blob(a)) &&
        return SWIPL_TMP_DIR
    return sym_text(a)
end

# PORT: pl-os.c verify_tmp_dir
"Is `tmpdir` an existing directory; if not, print the warning `invalid_tmp_dir(Dir, Reason)` and answer false (pl-os.c)."
function verify_tmp_dir(ld::PL_local_data{T}, tmpdir::String)::Bool where {T}
    ExistsDirectory(tmpdir) && return true
    msg = _message_term(
        ld, :invalid_tmp_dir, _err_atom(ld, mk_sym(T, Symbol(tmpdir))),
        _err_atom(ld, mk_sym(T, Symbol("no such directory")))
    )
    printMessage(ld, :warning, msg)                 # (to prevent ignoring return value warning)
    return false
end

# PORT: pl-os.c TemporaryFile
# DIVERGES: see the section's comment: the result is `(name, file)` — `file` the `Base.Filesystem.File` opened
# with O_CREAT|O_EXCL|O_WRONLY, mode 0600, when `with_file` (upstream's `fdp != NULL`), else `nothing` — or the errno
# that upstream leaves where it returns NULL_ATOM (`ENAMETOOLONG` for a name of PATH_MAX bytes or more; `ENOENT` after
# the warning of an invalid `tmp_dir`). DIVERGES: upstream reads whatever errno the warning's printing leaves (swipl 10.1.20 answers
# 'No such file or directory' in one run and 'Invalid argument' in another, for the same flag); both give `existence_error(
# temporary_file, Base)` and only the context's text differs, so `ENOENT` it is.
"""
    TemporaryFile(ld, id, ext, with_file) -> (name, file) or errno

Make the name of a unique temporary file `<tmp_dir>/swipl_<id>_<pid>_<n>.<ext>` and enter it in the registry the halt
and delete_file/1 read; with `with_file`, also create the file (pl-os.c).
"""
function TemporaryFile(
    ld::PL_local_data{T}, id::String, ext::String, with_file::Bool
)::Union{Tuple{String, Union{Nothing, Base.Filesystem.File}}, Int} where {T}
    gd = _query_gd(ld)
    tmpdir = tmp_dir(ld)
    verify_tmp_dir(ld, tmpdir) || return ENOENT
    while true
        gd.os_temp_counter += 1                     # ATOMIC_INC(&temp_counter)
        tmpid = gd.os_temp_counter
        sep = isempty(id) ? "" : "_"
        esep = isempty(ext) ? "" : "."
        temp = string(tmpdir, "/swipl_", id, sep, Libc.getpid(), "_", tmpid, esep, ext)
        ncodeunits(temp) >= PATH_MAX && return Int(ENAMETOOLONG)
        file = nothing
        if with_file
            file = try
                Base.Filesystem.open(
                    temp,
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
        push!(gd.os_tmp_files, temp)                # addNewHTable(GD->os.tmp_files, tname, true)
        return (temp, file)
    end
end

# PORT: pl-os.c free_tmp_name
# DIVERGES: the name is a `String` (no atom to unregister); the result is whether the file was removed.
"Remove the file `name` of the registry (pl-os.c)."
free_tmp_name(name::String)::Bool = RemoveFile(name) == 0

# PORT: pl-os.c DeleteTemporaryFile
# DIVERGES: `name` is the atom's text; the database is an argument.
"Delete `name` if it is a temporary file of the registry and forget it; false if it is none or the deletion failed (pl-os.c)."
function DeleteTemporaryFile(gd::PL_global_data, name::String)::Bool
    name in gd.os_tmp_files || return false
    delete!(gd.os_tmp_files, name)
    return free_tmp_name(name)
end

# PORT: pl-os.c RemoveTemporaryFiles
# DIVERGES: the database is an argument.
"Remove every file of the registry (a name of a file that was never created, or already deleted, is skipped) and empty it (pl-os.c)."
function RemoveTemporaryFiles(gd::PL_global_data)::Nothing
    t = copy(gd.os_tmp_files)
    empty!(gd.os_tmp_files)
    for name in t
        free_tmp_name(name)
    end
    return nothing
end

# ── the class A rows of pl-os.c, S13 ─────────────────────────────────────────────────────────────

# PORT: pl-os.c Getenv
# DIVERGES: returns the value, or `nothing` where upstream returns NULL; `len` is the size of the buffer upstream copies into
# (the value's bytes and the terminating NUL must fit: `l < len`), the copy itself is the returned `String`.
"""
    Getenv(name, len) -> Union{Nothing, String}

The value of the environment variable `name`, or `nothing` when it is not set or does not fit a buffer of `len` bytes (pl-os.c).
"""
function Getenv(name::String, len::Integer)::Union{Nothing, String}
    v = getenv3(name)
    v === nothing && return nothing                             # l == (size_t)-1
    return ncodeunits(v) < len ? v : nothing                    # l != (size_t)-1 && l < len
end

# ORIGINAL (S13): the byte at 1-based index `k` of `b`, NUL past its end: what the C code reads through `*e` and `*name`.
_c_at(b::Base.CodeUnits{UInt8, String}, k::Int)::UInt8 = k <= length(b) ? b[k] : 0x00

# PORT: pl-os.c matchName
# DIVERGES: strings, not pointers: returns the text `e` holds after the `=` (the empty string when `e` is the name alone, as
# upstream's pointer to the terminating NUL), or `nothing` for NULL. A NUL inside either string ends it, as in C.
"""
    matchName(e, name) -> Union{Nothing, String}

If the environment entry `e` (`NAME=value`, or `NAME`) is the variable `name`, its value; else `nothing` (pl-os.c).
"""
function matchName(e::String, name::String)::Union{Nothing, String}
    eb = codeunits(e)
    nb = codeunits(name)
    i = 1
    j = 1
    while _c_at(nb, j) != 0x00 && _c_at(eb, i) == _c_at(nb, j)  # while( *name && *e == *name )
        i += 1
        j += 1
    end
    c = _c_at(eb, i)
    if (c == UInt8('=') || c == 0x00) && _c_at(nb, j) == 0x00
        c == 0x00 && return ""
        i += 1
        k = i
        while _c_at(eb, k) != 0x00
            k += 1
        end
        return String(eb[i:(k - 1)])
    end
    return nothing
end

# PORT: pl-os.c clock_jitter
# DIVERGES: the local data is an argument (upstream's GET_LD); `modf(t*50000.0, &i)` takes the integral part `i` towards zero.
"The time `t` rounded down to 20 microseconds when the flag `mitigate_spectre` is set, else `t` (pl-os.c)."
function clock_jitter(ld::PL_local_data, t::Float64)::Float64
    if truePrologFlag(ld, PLFLAG_MITIGATE_SPECTRE)
        i = trunc(t * 50000.0)                                  # modf(t*50000.0, &i)
        t = i / 50000.0
    end

    return t
end

# PORT: pl-os.c ResetStdin
# DIVERGES: `Sinput` is `Suser_input(ld)` (src/os/pl-file.jl); the saved `GD->os.org_terminal` is the function set of that stream
# (`gd.os_org_terminal`, `nothing` while upstream's `read` is NULL), the only part of the record the function sets of this
# kernel have.
"Clear the buffer of the standard input and remember its function set the first time (pl-os.c `ResetStdin`)."
function ResetStdin(ld::PL_local_data)::Nothing
    s = Suser_input(ld)
    s.limitp = s.bufp = s.buffer
    gd = _query_gd(ld)
    gd.os_org_terminal === nothing && (gd.os_org_terminal = s.functions)
    return nothing
end

# ORIGINAL (S13): pl-os.c's `ctty_state`: what `save_ctty` records of one of the three standard streams: its descriptor, the
# duplicate `close_ctty` closes (-1: none), whether the stream is a terminal of another session, and the terminal's name.
# NOT KEPT: `tio` (the `struct termios`), read only by `restore_ctty`, which stays unwritten (a terminal is not reachable here).
"What `save_ctty` records of one standard stream (pl-os.c `ctty_state`)."
mutable struct ctty_state
    fd::Int                     # the stream's descriptor
    dup::Int                    # its close-on-exec duplicate, -1: none
    valid::Bool                 # a terminal we can restore
    name::String                # ttyname_r()
end
ctty_state() = ctty_state(-1, -1, false, "")

# PORT: pl-os.c close_ctty
# DIVERGES: the three states are a vector of `ctty_state`, not a pointer to an array of three.
"Close the duplicates of the three standard streams' terminals `save_ctty` made (pl-os.c)."
function close_ctty(state::AbstractVector{ctty_state})::Nothing
    for i in 1:3
        if state[i].dup >= 0
            ccall((:close, LIBC), Cint, (Cint,), Cint(state[i].dup))
        end
    end
    return nothing
end

# PORT: pl-os.c free_tmp_symbol
# DIVERGES: the name is the registry's key (the file name's text, see `gd.os_tmp_files`), not an atom; `value` is the `true`
# `addNewHTable` stored. `(void)value` and the cast of the result are upstream's.
"The free function of the table of temporary files: remove the file `name` (pl-os.c)."
function free_tmp_symbol(name::String, value::Bool)::Nothing
    free_tmp_name(name)
    return nothing
end

# PORT: pl-os.c dir_key
# DIVERGES: the bytes of `name` up to a NUL are hashed; `size` must be a power of two.
"The bucket (0-based) of the directory `name` in a table of `size` buckets: its MurmurHash2 masked by `size - 1` (pl-os.c)."
function dir_key(name::String, size::Integer)::UInt32
    b = codeunits(name)
    n = something(findfirst(==(0x00), b), length(b) + 1) - 1    # strlen(name)
    k = MurmurHashAligned2(b, n, MURMUR_SEED)
    return k & UInt32(size - 1)
end

# PORT: pl-os.c lookupCanonicalDirFromId
# DIVERGES: the database is an argument; `buf` is the `Base.Filesystem.StatStruct` of the directory (`st_ino` is its `inode`,
# `st_dev` its `device`); the result is `nothing` for NULL.
"The directory of the table with the device and inode of `buf`, or `nothing` (pl-os.c)."
function lookupCanonicalDirFromId(
        gd::PL_global_data, buf::Base.Filesystem.StatStruct
    )::Union{Nothing, CanonicalDir}
    tab = gd.os_dir_table
    if tab.size != 0
        for i in 1:tab.size
            dn = tab.entries[i]
            while dn !== nothing
                if dn.inode == buf.inode && dn.device == buf.device
                    return dn
                end
                dn = dn.next
            end
        end
    end

    return nothing
end
