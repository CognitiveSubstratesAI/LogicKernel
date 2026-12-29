# allow-new-artifact: a port of the pin's src/pl-main.c, read in full from the pin for this file
# UPSTREAM: swipl-devel src/pl-main.c @ b610936f1d70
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
    gd = _argv_traditional(argv) ? traditional_global_data(T) : PL_global_data{T}()
    setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, executable)
    return (gd, PL_local_data{T}(gd))
end

# ORIGINAL: the entry of `julia -m LogicKernel [args]` and of the Pkg app `swipl`; the program that starts the kernel again is the start command.
(@main)(args::Vector{String})::Cint =
    start_swipl(String["swipl"; args], joinpath(dirname(@__DIR__), "bin", "swipl"))
