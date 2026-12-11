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
# Unwritten: the rest of pl-os.c (the signals), the Windows and HAVE_TIMES branches, the
# `mitigate_spectre` flag's `clock_jitter` (the flag table, F1).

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
# upstream's. NOT PORTED: `clock_jitter` (the `mitigate_spectre` flag).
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
# DIVERGES: NOT PORTED: `clock_jitter` (the `mitigate_spectre` flag).
"The seconds since the Epoch, to the nanosecond (`clock_gettime(CLOCK_REALTIME)`, pl-os.c)."
function WallTime()::Float64
    t = _clock_gettime(CLOCK_REALTIME)
    return t === nothing ? time() : t           # (no fallback upstream: the call cannot fail)
end

# PORT: pl-os.c CpuCount
# (pl-os.c:381-390 at the pin: the `HAVE_SC_NPROCESSORS_CONF` branch, the one of Linux; THR-A19)
# DIVERGES: `_SC_NPROCESSORS_ONLN` is its Linux (glibc) value, 84; the other branches (`/proc/cpuinfo`, `sysctlbyname`, the Windows
# `CpuCount` of pl-nt.c) are for other systems.
"The number of processors that are online: `sysconf(_SC_NPROCESSORS_ONLN)` (pl-os.c)."
function CpuCount()::Int
    return Int(ccall((:sysconf, LIBC), Clong, (Cint,), Cint(84)))     # (int)sysconf(_SC_NPROCESSORS_ONLN)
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
# DIVERGES: the database is an argument; the result is `nothing` where upstream returns NULL.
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
        d.inode = id[2]                                         # inode/device changed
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
# DIVERGES: `PL_LOCK(L_OS)` around `cwd_unlocked` is not taken (no threads share a database's working directory cache here; THREAD:
# a second thread would need the lock when threads are ported); the result is a `String`, not a caller's buffer.
"The current working directory, canonical and ending in `/`, or `nothing` after raising the error (pl-os.c)."
PL_cwd(ld::PL_local_data)::Union{Nothing, String} = cwd_unlocked(ld)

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

# ── LEFTROWS7: the features, memory and error-text rows of pl-os.c ───────────────────────────────────────────────────────────

# PORT: pl-os.c OsError
# DIVERGES: `errno` is an argument (the zero-argument method reads Julia's `Libc.errno()`, the calling task's); the text is a
# `String`, where upstream returns a `char *` into `strerror`'s buffer.
"The text of the OS error `errno` (pl-os.c: `strerror(errno)`)."
OsError(errno::Int)::String = Base.Libc.strerror(errno)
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

# PORT: pl-os.c FreeMemory
# DIVERGES: upstream reads `getrlimit(RLIMIT_DATA)` and returns `(uintptr_t)-1` for `RLIM_INFINITY`, else the limit less `UsedMemory()`;
# no `getrlimit` here (a new `ccall` would need an entry in test/test_type_discipline.jl's allowlist): the unlimited answer, -1 as an
# `Int`, which is what swipl 10.1.20 gives on Linux with the default limit.
"The memory still free (pl-os.c); -1, unlimited."
FreeMemory()::Int = -1
