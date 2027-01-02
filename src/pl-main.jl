# allow-new-artifact: a port of the pin's src/pl-main.c, read in full from the pin for this file
# UPSTREAM: swipl-devel src/pl-main.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# MAIN (pl-main.c): the `main()` of the `swipl` executable. This kernel is a library: the host's entry is Julia's
# `PL_initialise!`/`PL_toplevel` (src/pl-init.jl, src/pl-pro.jl), and `main` below is the sequence upstream's `main()` runs,
# on a database and a local data the caller owns (no module-level state). Also here: the malloc anchor `main` calls first and
# the AddressSanitizer default options the sanitizer build asks the program for. PLATFORM-ONLY, no code: `consoleHandlerRoutine`
# and `claim_control_c` (`O_CTRLC`: Windows consoles, `__WINDOWS__` and not `SWIPL_EPILOG`, pl-main.c:54-56), `wmain` (the
# `HAVE_WMAIN` entry, Windows only, pl-main.c:58) and `wWinMain` (`SWIPL_EPILOG` and `__WINDOWS__`, pl-main.c:177).

# PORT: pl-main.c force_malloc_dependency
# DIVERGES: the point of the C function is a link-time dependency on `malloc` of the main program, so an alternative malloc
# library is linked before the system's; Julia links nothing of that kind, so the call only does the `malloc(1)` upstream does
# and, as there, nothing frees it. Upstream keeps the pointer in the file static `_PL_tc_malloc_base`; a module-level `Ref` is
# forbidden here (tools/lint_globals.jl), so the pointer is the answer and `main` keeps it in a local of that name.
"Make the program depend on `malloc`: answer the pointer of `malloc(1)`, which upstream keeps in `_PL_tc_malloc_base` (pl-main.c)."
force_malloc_dependency()::Ptr{Cvoid} = Libc.malloc(1)

# PORT: pl-main.c __asan_default_options
# DIVERGES: upstream compiles it only `#ifdef __SANITIZE_ADDRESS__` and returns a `const char*` the sanitizer runtime reads; the
# port returns the String (no sanitizer reads it from Julia).
"The options AddressSanitizer is given by default: no leak detection (pl-main.c)."
__asan_default_options()::String = "detect_leaks=0"

# ── S13IOTHR (EXPERIMENT, OFF BY DEFAULT): one thread of its own for Julia's event loop ──
# Upstream's timed waits (`pthread_cond_timedwait`, `nanosleep`, `waitpid`) depend on no other thread. Here a `Timer`, a `sleep` and a
# `wait(::Process)` end when the event loop has turned, and outside a threaded region only the thread `io_loop_tid` runs it, thread 1 unless
# it is moved (Julia 1.13.5, src/threading.c:938, src/scheduler.c:508-535): another thread's wait is late while thread 1 is inside a C call.
# The waits of the kernel that need the loop: a read or a write on a terminal or pipe and `pclose` (src/os/pl-stream.jl) and `shell`
# (src/os/pl-os.jl), all of which end by a libuv handle. The timed waits (`cv_timedwait`, `thread_join`, `mutex_lock`, `sleep/1`,
# `process_wait`, the signal slices of a read) and the alarms have a clock thread of their own and do not need it.
# `Base.Experimental.make_io_thread` (base/experimental.jl:485-506) moves it to a thread that does nothing else. It is process-wide and there is no
# call to end the thread, so only a process of the kernel's own asks for it: `main`, and the test runner (test/runtests.jl).

# ORIGINAL: S13IOTHR, no counterpart in swipl-devel (see above).
"The environment variable that asks for an event loop thread, with the value `1`."
const IO_THREAD_SETTING = "LOGICKERNEL_IO_THREAD"

# ORIGINAL: S13IOTHR. `make_io_thread` does not wait until the new thread has the loop and Julia exports no way to ask, so a timer tells it:
# the calling thread (thread 1, the loop's owner at the start) stays inside a C call and does not yield, so only another thread can fire it.
"Whether a thread other than the calling one runs the event loop, asked for at most `limit` seconds; call it on thread 1."
function io_loop_elsewhere(limit::Float64)::Bool
    timer = Timer(_ -> nothing, 0.001)
    start = time_ns()
    fired = false
    while !fired && (time_ns() - start) / 1.0e9 < limit
        @ccall gc_safe = true usleep(500::Cuint)::Cint
        fired = @atomic timer.set
    end
    _timer_stop(timer)
    return fired
end

# ORIGINAL: S13IOTHR. A new thread of the system takes the signal mask of the thread that makes it. The start command leaves the four
# signals of `OS_SIGNALS_LISTENED` unblocked in thread 1 while the kernel boots (`start_swipl`); the loop's thread is to block them as
# Julia's own threads do, so that such a signal to the process is taken by thread 1 or by Julia's listener and by no third thread.
"`Base.Experimental.make_io_thread` with the signals of `OS_SIGNALS_LISTENED` blocked in the new thread; thread 1 keeps its mask."
function _make_io_thread_masked()::Nothing
    blocked = map(sig -> _os_sigmask(0, sig), OS_SIGNALS_LISTENED)      # block; whether each was blocked before
    try
        Base.Experimental.make_io_thread()
    finally
        for i in eachindex(OS_SIGNALS_LISTENED)
            blocked[i] || _os_sigmask(1, OS_SIGNALS_LISTENED[i])
        end
    end
    return nothing
end

# ORIGINAL: S13IOTHR. Not while a package image is written (the thread would be one more that must end first), and only from thread 1.
# A second call finds the loop elsewhere and makes no second thread.
"""Give Julia's event loop a thread of its own when the environment asks for it (`LOGICKERNEL_IO_THREAD=1`); whether such a thread runs it.
Off by default. For a process of the kernel's own only, at its start and before the OS signal handlers are installed."""
function start_io_thread()::Bool
    get(ENV, IO_THREAD_SETTING, "") == "1" || return false
    (Sys.iswindows() || Threads.threadid() != 1) && return false
    ccall(:jl_generating_output, Cint, ()) == 0 || return false
    io_loop_elsewhere(0.02) && return true
    _make_io_thread_masked()
    return io_loop_elsewhere(10.0)
end

# PORT: pl-main.c main
# DIVERGES: the database and the local data are arguments (upstream's globals), and the process arguments are `argv` (the
# program name first); with `--traditional` among them the database is one of `traditional_global_data`; `SWIPL_EPILOG` (a build flag of the `swipl-win` executable) is the keyword `epilog`, false for `swipl`.
# `claim_control_c()` (O_CTRLC: Windows only) is not called, and `PL_initialise` is `PL_initialise!` of src/pl-init.jl, with the
# keyword `os_signals` (upstream's handlers are always installed; the precompile workload installs none). Upstream's
# `exit(status)` does not return; where the seam `gd.halt_exit` is off (a test that embeds the kernel, src/pl-global.jl) the
# call returns, so `main` stops where the first status was recorded in `gd.halt_exited` and answers that status (`_main_ended`).
# The final `PL_halt(status)` is followed by `return status`, as upstream's.
"""The `swipl` executable's `main`: set the `epilog` flag where the build is an epilog one, `PL_initialise!` (halt with 1 when it
fails), run `PL_toplevel` and halt with 0 when it succeeded, else 1; answers the status (pl-main.c)."""
function main(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::AbstractVector{<:AbstractString};
    epilog::Bool=false, os_signals::Bool=true
)::Int where {T}
    _PL_tc_malloc_base = force_malloc_dependency()  # upstream's file static of that name

    if epilog
        PL_set_prolog_flag(gd, ld, "epilog", true)
    end

    gd.halt_exit && start_io_thread()               # S13IOTHR: off unless the environment asks; never in an embedded kernel

    ok = PL_initialise!(gd, ld, argv; os_signals)
    _main_ended(gd) && return gd.halt_exited[1]

    if !ok
        PL_halt(gd, ld, 1) || return 1          # the halt went through where upstream's `exit` does not return
    end

    status = PL_toplevel(gd, ld) ? 0 : 1
    _main_ended(gd) && return gd.halt_exited[1]
    PL_halt(gd, ld, status)

    return status
end

# ORIGINAL: with the seam `gd.halt_exit` off, `exit(status)` of upstream's `PL_halt` has returned and recorded its status in
# `gd.halt_exited`: the process would have ended there.
"Whether a `PL_halt` of `gd` has gone through with the exit seam off, where upstream's `exit` would have ended the process."
_main_ended(gd::PL_global_data)::Bool = !gd.halt_exit && !isempty(gd.halt_exited)

# ORIGINAL: what the loader of the C program does before `main`: there the process has one database and its own file. The start command
# (bin/swipl) and the Pkg app `swipl` (Project.toml) come in here. `executable` is the file that starts this kernel again; the process's own
# file is Julia, which reads `-f` and `-g` its own way, so the flag is written before `PL_initialise!` looks (see `initPaths`).
# `invokelatest`: Julia compiles a function's callees before the function runs, and here that is most of the kernel; a signal in that time is
# to end the program too, so the first step stands in a function of its own.
"Run `main` as the program `executable` on a new database of the default term type, `argv` with the program name first; answers the status."
function start_swipl(argv::Vector{String}, executable::String)::Int
    _os_signals_listener!(false)                        # a signal during the boot ends the program, until `initOSSignals!`
    return invokelatest(_start_swipl, argv, executable)::Int
end

"The database, its local data and `main` for `start_swipl`."
function _start_swipl(argv::Vector{String}, executable::String)::Int
    gd, ld = _swipl_engine(argv, executable)
    return main(gd, ld, argv)
end

# ORIGINAL: the steps of `start_swipl` before `main`, apart so that the precompile workload (src/precompile_workload.jl) runs them too.
"A new database of the default term type for the program `executable` with the arguments `argv`, and its local data."
function _swipl_engine(
    argv::Vector{String}, executable::String
)::Tuple{PL_global_data{DefaultTerm}, PL_local_data{DefaultTerm}}
    T = DefaultTerm
    executable = _executable_program(executable, _package_dir())
    gd = _new_database(T, argv; carried=_carries_state(executable), command=true)
    setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, executable)
    # `#ifdef EXEC_FORMAT` (pl-prologflag.c:2584): the format of the program. library(qsave) gives a program of the format `elf` its state
    # with objcopy(1), which refuses a script; without the flag it writes the state behind the header.
    if _is_script(executable)
        name = mk_sym(T, :executable_format)
        deletePrologFlag!(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name))
    end
    return (gd, PL_local_data{T}(gd))
end

# ORIGINAL: upstream's program is always one of the platform's format.
"Whether the program `file` is a script: its first two bytes are `#!`."
function _is_script(file::String)::Bool
    isfile(file) || return false
    return open(io -> read(io, 2) == b"#!", file, "r")
end

# ORIGINAL: upstream's flag `executable` is the machine program, which a stand-alone state copies; here it is a script, and the copy must
# hold the project folder: tools/build_home.jl writes it as home/bin/swipl (see bin/swipl).
# DIVERGES: where the program is the project's own bin/swipl and that header is built, the flag `executable` is the header.
"The program that the flag `executable` names: `home/bin/swipl` of `root` where `executable` is `root`'s bin/swipl, else `executable`."
function _executable_program(executable::String, root::String)::String
    header = joinpath(root, "home", "bin", "swipl")
    script = joinpath(root, "bin", "swipl")
    isfile(header) && isfile(executable) && isfile(script) || return executable
    return samefile(executable, script) ? header : executable
end

# ORIGINAL: the directory of the package at run time. Julia folds `@__DIR__` when the package is compiled, so a system image built on
# another machine (tools/build_sysimage.jl) would name that machine's folder; upstream's installed tree may move the same way, which
# its `findHome` finds beside the executable.
"The directory of the checkout the program runs: that of the project `project` (`Base.active_project()`) when it holds this
package's sources, else `built`, the folder the module was compiled from."
function _package_dir(project::Union{Nothing, String}, built::String)::String
    if project !== nothing
        dir = dirname(project)
        isfile(joinpath(dir, "src", "LogicKernel.jl")) && return dir
    end
    return built
end

# ORIGINAL: `_package_dir` of this module.
"The directory of this package at run time."
_package_dir()::String = _package_dir(Base.active_project(), dirname(@__DIR__))

# ORIGINAL: the entry of `julia -m LogicKernel [args]` and of the Pkg app `swipl`; the program that starts the kernel again is the start command.
(@main)(args::Vector{String})::Cint =
    start_swipl(String["swipl"; args], joinpath(_package_dir(), "bin", "swipl"))
