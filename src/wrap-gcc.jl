# UPSTREAM: swipl-devel src/wrap-gcc.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Author:        Danielle Church
# COPYRIGHT: Copyright (c)  2021, SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/wrap-gcc.c, read from the pin (git show 18168e62) for this file
#
# WRAP-GCC (wrap-gcc.c), PLAT8: the build-time program that runs the C compiler for a profile-guided build and writes
# its output file only when the compile succeeded. It is called as `wrap-gcc pgo_tag /path/to/gcc args...`: every `-o`
# argument of the compiler's command line is rewritten to a temporary name (the same name with every occurrence of
# `pgo_tag` cut out), the compiler is run, and on exit status 0 the temporary file is renamed to the name asked for.
# The file holds one function, `main`.
#
# THE PROCESS CALLS (DIVERGES): `fork`/`execvp`/`wait`, `rename`, `kill(getpid(), sig)` and `fprintf(stderr, ...)` are
# the four arguments of `wrapgcc_main` after the command line, as callables, so a test drives the program without
# spawning a compiler: `spawn_wait(argv) -> status` answers the raw `wait` status (the exit code in bits 8-15, the
# terminating signal in bits 0-6, as glibc lays it out), `rename_file(from, to)` answers `nothing` or the `strerror`
# text of the failure, `kill_self(sig)` delivers the signal to the process, `err(text)` writes the text to the standard
# error. The one-argument form passes the process's own. C's `exit(code)` is the returned code (the caller, the
# program's entry point, exits with it). A program the compiler path cannot start: C's forked child returns from
# `execvp` and goes on running `main` a second time (nothing is specified there); `_wrapgcc_spawn_wait` answers
# exit status 127 for it, the status a shell gives.
#
# C STRINGS: a file name is a `String`; `strstr` is `findfirst` over it (a valid UTF-8 name: the bytes `strstr` compares
# are those of the characters).

# ORIGINAL (PLAT8): glibc's `WIFEXITED(status)` (bits.h): the low seven bits of a wait status are zero.
"`WIFEXITED(status)`: the process ended by `exit` (the terminating-signal bits are zero)."
function _wait_wifexited(status::Int)::Bool
    return (status & 0x7f) == 0
end

# ORIGINAL (PLAT8): glibc's `WEXITSTATUS(status)`.
"`WEXITSTATUS(status)`: the exit code, bits 8-15 of the wait status."
function _wait_wexitstatus(status::Int)::Int
    return (status & 0xff00) >> 8
end

# ORIGINAL (PLAT8): glibc's `WIFSIGNALED(status)`: a terminating signal in 1..0x7e (0x7f is a stopped process).
"`WIFSIGNALED(status)`: the process was ended by a signal."
function _wait_wifsignaled(status::Int)::Bool
    sig = status & 0x7f
    return sig >= 1 && sig <= 0x7e
end

# ORIGINAL (PLAT8): glibc's `WTERMSIG(status)`.
"`WTERMSIG(status)`: the signal that ended the process, the low seven bits of the wait status."
function _wait_wtermsig(status::Int)::Int
    return status & 0x7f
end

# ORIGINAL (PLAT8): `fork()` + `execvp(argv[0], argv)` + `wait(&status)` as one call, answering the wait status.
"""
    _wrapgcc_spawn_wait(argv) -> Int

Run the program `argv[1]` (searched on `PATH`) with the arguments `argv[2:end]`, standard streams inherited, and answer
the raw `wait` status: `exit_code << 8`, or the terminating signal number. A program that cannot be started answers
`127 << 8`.
"""
function _wrapgcc_spawn_wait(argv::Vector{String})::Int
    p = try
        run(ignorestatus(Cmd(argv)); wait=true)
    catch
        return 127 << 8
    end
    if p.termsignal != 0
        return Int(p.termsignal)
    end

    return (Int(p.exitcode) & 0xff) << 8
end

# ORIGINAL (PLAT8): libc's `rename(from, to)`: `nothing` on success, the `strerror(errno)` text on failure.
"`rename(from, to)`: `nothing` when it worked, the `strerror` text of the failure otherwise."
function _wrapgcc_rename(from::String, to::String)::Union{Nothing, String}
    try
        Base.Filesystem.rename(from, to)
    catch e
        if e isa Base.IOError
            return Libc.strerror(-e.code)
        end
        rethrow()
    end

    return nothing
end

# ORIGINAL (PLAT8): `kill(getpid(), sig)`.
"`kill(getpid(), sig)`: deliver the signal `sig` to this process."
function _wrapgcc_kill_self(sig::Int)::Nothing
    ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)

    return nothing
end

# ORIGINAL (PLAT8): `fprintf(stderr, "%s", text)`.
"Write `text` to the standard error."
function _wrapgcc_err(text::String)::Nothing
    print(_std_io(Base.stderr, 2), text)

    return nothing
end

# PORT: wrap-gcc.c main as wrapgcc_main
# DIVERGES: an empty `pgo_tag` ends the cut-out loop at once and leaves the name as it is. The process calls are the arguments (see the header); the return value is
# the exit code (C's `exit` or `return`), `-1` when the signal of a compiler that was killed did not end this process.
"""
    wrapgcc_main(argv, spawn_wait, rename_file, kill_self, err) -> Int

`main` of wrap-gcc.c: `argv[1]` is the program's name, `argv[2]` the PGO tag, `argv[3]` the compiler and the rest its
arguments. The name after every `-o` is cut of the tag and handed to the compiler in its place; when the compiler ends with
status 0 and a `-o` was seen, the temporary file is renamed to the name that was asked for. A command line with fewer than
three words is a usage error (1); a failed rename is an error (1); otherwise the compiler's exit code is the result.
"""
function wrapgcc_main(
    argv::Vector{String}, spawn_wait, rename_file, kill_self, err
)::Int
    argc = length(argv)
    if argc < 3
        err("Usage: " * argv[1] * " pgo_tag /path/to/gcc args...\n")
        return 1
    end

    pgo_suffix = argv[2]
    outfile = nothing
    tempfile = nothing
    dash_o = false

    args = argv[3:end]

    for i in 1:length(args)
        if dash_o
            dash_o = false
            outfile = args[i]
            tempfile = outfile
            tagloc = findfirst(pgo_suffix, tempfile)
            while tagloc !== nothing && !isempty(pgo_suffix)
                tempfile =
                    tempfile[1:prevind(tempfile, first(tagloc))] *
                    tempfile[nextind(tempfile, last(tagloc)):end]
                tagloc = findfirst(pgo_suffix, tempfile)
            end
            args[i] = tempfile
        elseif args[i] == "-o"
            dash_o = true
        end
    end

    status = spawn_wait(args)

    if status == 0 && tempfile !== nothing && outfile !== nothing    # (`outfile` is set with `tempfile`)
        failure = rename_file(tempfile, outfile)
        if failure !== nothing
            err(
                "ERROR: moving " * tempfile * " to " * outfile * " failed: " * failure *
                "\n"
            )
            return 1
        end
        return 0
    end
    if _wait_wifexited(status)
        return _wait_wexitstatus(status)
    end
    if _wait_wifsignaled(status)
        kill_self(_wait_wtermsig(status))
    end

    return -1
end

# ORIGINAL (PLAT8): the program's entry: `main` with the process's own spawn, rename, kill and standard error.
"`wrapgcc_main(argv)`: `wrap-gcc` itself, with the real compiler call, `rename`, `kill` and standard error."
function wrapgcc_main(argv::Vector{String})::Int
    return wrapgcc_main(
        argv, _wrapgcc_spawn_wait, _wrapgcc_rename, _wrapgcc_kill_self, _wrapgcc_err
    )
end
